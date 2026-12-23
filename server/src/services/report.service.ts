import type { ReportReason, ReportStatus, ReportTargetType } from '../constants/enums.js';
import type { UnitOfWork } from '../db/prisma.js';
import type { ReportRepository } from '../repositories/report.repository.js';
import { isAppError, conflict, notFound } from '../utils/errors.js';
import { audit } from '../utils/audit.js';
import { decodeTimeCursor, pageLimit, timeCursor, toPage } from '../utils/pagination.js';
import type { AdminService } from './admin.service.js';
import type { ModerationService } from './moderation.service.js';
import type { NotificationService } from './notification.service.js';
import type { PlaceService } from './place.service.js';
import type { PostService } from './post.service.js';
import type { Actor } from './ride.service.js';

export interface ReportTargetRef {
  targetType: ReportTargetType;
  targetId: string;
}

/** How the item is named in messages to riders ("the comment you reported"). */
const NOUN: Record<ReportTargetType, string> = {
  post: 'post',
  comment: 'comment',
  user: 'profile',
  place: 'place',
  journey: 'journey',
  groupMessage: 'message',
};

/** Reporters listed per item in the queue. */
const REPORTERS_SHOWN = 20;

const NO_OPEN_REPORTS = () => notFound('There are no open reports for this item.', 'REPORT_NOT_FOUND');

export interface ReportDeps {
  admin: AdminService;
  posts: PostService;
  places: PlaceService;
  moderation: ModerationService;
  notifications: NotificationService;
}

/**
 * Riders flag posts, comments, profiles, places, journeys and group messages;
 * the superadmin team reviews each flagged item once and removes it, disables
 * its author or dismisses the reports.
 */
export class ReportService {
  constructor(
    private readonly uow: UnitOfWork,
    private readonly repo: ReportRepository,
    private readonly deps: ReportDeps,
  ) {}

  /** Files a report. Reporting the same item again updates the earlier report. */
  async report(
    reporter: Actor,
    input: { targetType: ReportTargetType; targetId: string; reason: ReportReason; note?: string },
  ) {
    const target = await this.repo.findTarget(input.targetType, input.targetId, reporter.id);
    if (!target) throw notFound('This could not be found. It may have been removed.', 'TARGET_NOT_FOUND');
    if (target.authorId === reporter.id)
      throw conflict('You cannot report your own content.', 'CANNOT_REPORT_SELF');
    return this.repo.upsert({
      reporterId: reporter.id,
      targetType: input.targetType,
      targetId: input.targetId,
      authorId: target.authorId,
      reason: input.reason,
      note: input.note?.trim() ?? '',
      preview: target.preview,
    });
  }

  /** Reported items in one status, each with its reports, newest first. */
  async queue(query: { status?: ReportStatus; reason?: ReportReason; limit?: number; cursor?: string }) {
    const status = query.status ?? 'open';
    const limit = pageLimit(query.limit);
    const rows = await this.repo.groupsPage(status, query.reason, decodeTimeCursor(query.cursor), limit);
    const page = toPage(rows, limit, (row) => timeCursor(row.lastReportedAt, row.targetId));
    const targets = page.items.map(({ targetType, targetId }) => ({ targetType, targetId }));
    const userIds = [
      ...new Set(
        page.items.flatMap((row) => [row.authorId, row.resolvedById]).filter((id): id is string => !!id),
      ),
    ];
    const [reports, users, existing, groups] = await Promise.all([
      this.repo.reportsFor(status, targets),
      this.repo.usersByIds(userIds),
      this.repo.existing(targets),
      this.repo.messageGroups(targets.filter((t) => t.targetType === 'groupMessage').map((t) => t.targetId)),
    ]);
    const usersById = new Map(users.map((u) => [u.id, u]));
    const groupOf = new Map(groups.map((m) => [m.id, m.group]));
    const key = (t: ReportTargetRef) => `${t.targetType}:${t.targetId}`;
    const reportsByTarget = new Map<string, typeof reports>();
    for (const report of reports) {
      const list = reportsByTarget.get(key(report)) ?? [];
      if (list.length < REPORTERS_SHOWN) list.push(report);
      reportsByTarget.set(key(report), list);
    }
    return {
      nextCursor: page.nextCursor,
      items: page.items.map((row) => {
        const author = row.authorId ? usersById.get(row.authorId) : undefined;
        const resolver = row.resolvedById ? usersById.get(row.resolvedById) : undefined;
        const group = groupOf.get(row.targetId);
        return {
          targetType: row.targetType,
          targetId: row.targetId,
          status,
          reason: row.reason,
          reportCount: row.reportCount,
          firstReportedAt: row.firstReportedAt,
          lastReportedAt: row.lastReportedAt,
          preview: row.preview,
          contentExists: existing.has(row.targetId),
          author: author ?? null,
          group: group ?? null,
          reports: (reportsByTarget.get(key(row)) ?? []).map((r) => ({
            id: r.id,
            reason: r.reason,
            note: r.note,
            createdAt: r.createdAt,
            reporter: r.reporter,
          })),
          resolvedAt: row.resolvedAt,
          outcome: row.outcome,
          resolvedBy: resolver ? { id: resolver.id, name: resolver.name } : null,
        };
      }),
    };
  }

  summary() {
    return this.repo.summary(new Date());
  }

  /**
   * Removes the reported item (profiles can't be removed here: disable the
   * account instead), closes its reports and tells the reporters.
   */
  async remove(admin: Actor, target: ReportTargetRef): Promise<void> {
    if (target.targetType === 'user')
      throw conflict(
        'Profiles cannot be removed from a report. Disable the account instead.',
        'CANNOT_REMOVE_PROFILE',
      );
    if (!(await this.repo.openSummary(target))) throw NO_OPEN_REPORTS();
    try {
      await this.removeContent(admin, target);
    } catch (err) {
      // Already gone (its author deleted it, say): the reports still close.
      if (!(isAppError(err) && err.statusCode === 404)) throw err;
    }
    await this.close(
      admin,
      target,
      'resolved',
      'removed',
      `We removed the ${NOUN[target.targetType]} you reported.`,
    );
  }

  /** Disables the reported item's author (signing them out everywhere) and closes the reports. */
  async disableAuthor(admin: Actor, target: ReportTargetRef): Promise<void> {
    const open = await this.repo.openSummary(target);
    if (!open) throw NO_OPEN_REPORTS();
    if (!open.authorId) throw notFound('The author’s account no longer exists.', 'USER_NOT_FOUND');
    await this.deps.admin.setDisabled(admin, open.authorId, true, `Reported for ${open.reason}`);
    await this.close(
      admin,
      target,
      'resolved',
      'authorDisabled',
      `We took action on the ${NOUN[target.targetType]} you reported.`,
    );
  }

  /** Closes the reports without acting on the item. Reporters are not told. */
  async dismiss(admin: Actor, target: ReportTargetRef): Promise<void> {
    if (!(await this.repo.openSummary(target))) throw NO_OPEN_REPORTS();
    await this.close(admin, target, 'dismissed', 'dismissed', null);
  }

  private async removeContent(admin: Actor, { targetType, targetId }: ReportTargetRef) {
    const { posts, places, admin: adminService, moderation } = this.deps;
    switch (targetType) {
      case 'post':
        return posts.remove(admin, targetId);
      case 'comment':
        return adminService.removeComment(admin, targetId);
      case 'place':
        return places.remove(admin, targetId);
      case 'journey':
        return moderation.removeJourney(admin, targetId);
      case 'groupMessage':
        return moderation.removeGroupMessage(admin, null, targetId);
      case 'user':
        return;
    }
  }

  private async close(
    admin: Actor,
    target: ReportTargetRef,
    status: Exclude<ReportStatus, 'open'>,
    outcome: string,
    message: string | null,
  ) {
    await this.uow.run(async (ctx) => {
      const reporters = await this.repo.close(ctx.db, target, { status, outcome, resolvedById: admin.id });
      if (reporters.length === 0) throw NO_OPEN_REPORTS();
      await audit(ctx.db, {
        actorId: admin.id,
        action: `report.${outcome}`,
        targetType: 'report',
        targetId: target.targetId,
        details: { item: target.targetType, reports: reporters.length },
      });
      if (message) {
        await this.deps.notifications.notifyMany(
          ctx,
          reporters.map((recipientId) => ({
            recipientId,
            type: 'moderation' as const,
            title: 'Thanks for your report',
            body: message,
          })),
        );
      }
    });
  }
}
