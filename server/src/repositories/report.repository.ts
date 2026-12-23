import type { ReportReason, ReportStatus, ReportTargetType } from '../constants/enums.js';
import { Prisma, type Db, type PrismaClient } from '../db/prisma.js';

/** What a report points at, read when it is filed: who wrote it and what it said. */
export interface ReportTarget {
  authorId: string;
  preview: string;
}

/** One reported item in the queue: all its reports in one status, rolled up. */
export interface ReportGroupRow {
  targetType: ReportTargetType;
  targetId: string;
  reason: ReportReason;
  reportCount: number;
  firstReportedAt: Date;
  lastReportedAt: Date;
  preview: string;
  authorId: string | null;
  resolvedAt: Date | null;
  outcome: string | null;
  resolvedById: string | null;
}

const clip = (text: string, max = 500) => (text.length > max ? `${text.slice(0, max - 1)}…` : text);

/** Rider reports and the superadmin report queue. */
export class ReportRepository {
  constructor(private readonly prisma: PrismaClient) {}

  /**
   * The reported item's author and text, or null when it does not exist or
   * the reporter may not see it (a journey that is private, or for followers
   * of someone they don't follow).
   */
  async findTarget(type: ReportTargetType, id: string, reporterId: string): Promise<ReportTarget | null> {
    switch (type) {
      case 'post': {
        const row = await this.prisma.post.findUnique({
          where: { id },
          select: { authorId: true, text: true },
        });
        return row && { authorId: row.authorId, preview: clip(row.text) };
      }
      case 'comment': {
        const row = await this.prisma.comment.findUnique({
          where: { id },
          select: { authorId: true, text: true },
        });
        return row && { authorId: row.authorId, preview: clip(row.text) };
      }
      case 'user': {
        const row = await this.prisma.user.findUnique({
          where: { id },
          select: { id: true, name: true, bio: true },
        });
        return row && { authorId: row.id, preview: clip(row.bio ? `${row.name}: ${row.bio}` : row.name) };
      }
      case 'place': {
        const row = await this.prisma.place.findUnique({
          where: { id },
          select: { authorId: true, name: true, description: true },
        });
        return row && { authorId: row.authorId, preview: clip(`${row.name}: ${row.description}`) };
      }
      case 'journey': {
        const row = await this.prisma.journey.findFirst({
          where: {
            id,
            OR: [
              { visibility: 'public' },
              { visibility: 'followers', user: { followers: { some: { followerId: reporterId } } } },
            ],
          },
          select: { userId: true, title: true, description: true },
        });
        return (
          row && {
            authorId: row.userId,
            preview: clip(row.description ? `${row.title}: ${row.description}` : row.title),
          }
        );
      }
      case 'groupMessage': {
        const row = await this.prisma.groupMessage.findUnique({
          where: { id },
          select: { senderId: true, text: true },
        });
        return row && { authorId: row.senderId, preview: clip(row.text) };
      }
    }
  }

  /** Files a report, or updates the reporter's earlier one for the same item and reopens it. */
  upsert(data: {
    reporterId: string;
    targetType: ReportTargetType;
    targetId: string;
    authorId: string;
    reason: ReportReason;
    note: string;
    preview: string;
  }) {
    const { reporterId, targetType, targetId, ...rest } = data;
    return this.prisma.report.upsert({
      where: { reporterId_targetType_targetId: { reporterId, targetType, targetId } },
      create: data,
      update: { ...rest, status: 'open', outcome: null, resolvedAt: null, resolvedById: null },
      select: { id: true, targetType: true, targetId: true, reason: true, status: true, createdAt: true },
    });
  }

  /** Reported items in one status, most recently reported first (keyset on lastReportedAt, targetId). */
  groupsPage(
    status: ReportStatus,
    reason: ReportReason | undefined,
    after: [Date, string] | null,
    limit: number,
  ) {
    const reasonFilter = reason ? Prisma.sql`AND bool_or(reason = ${reason}::report_reason)` : Prisma.empty;
    const keyset = after
      ? Prisma.sql`AND (max(created_at), target_id) < (${after[0]}, ${after[1]}::uuid)`
      : Prisma.empty;
    return this.prisma.$queryRaw<ReportGroupRow[]>`
      SELECT target_type::text AS "targetType", target_id AS "targetId",
             (mode() WITHIN GROUP (ORDER BY reason))::text AS reason,
             count(*)::int AS "reportCount",
             min(created_at) AS "firstReportedAt", max(created_at) AS "lastReportedAt",
             (array_agg(preview ORDER BY created_at DESC))[1] AS preview,
             (array_agg(author_id ORDER BY created_at DESC))[1] AS "authorId",
             max(resolved_at) AS "resolvedAt",
             (array_agg(outcome ORDER BY resolved_at DESC NULLS LAST))[1] AS outcome,
             (array_agg(resolved_by_id ORDER BY resolved_at DESC NULLS LAST))[1] AS "resolvedById"
      FROM reports
      WHERE status = ${status}::report_status
      GROUP BY target_type, target_id
      HAVING true ${reasonFilter} ${keyset}
      ORDER BY max(created_at) DESC, target_id DESC
      LIMIT ${limit + 1}`;
  }

  /** The individual reports behind the given items, newest first. */
  reportsFor(status: ReportStatus, targets: Array<{ targetType: ReportTargetType; targetId: string }>) {
    if (targets.length === 0) return Promise.resolve([]);
    return this.prisma.report.findMany({
      where: { status, OR: targets.map(({ targetType, targetId }) => ({ targetType, targetId })) },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      select: {
        id: true,
        targetType: true,
        targetId: true,
        reason: true,
        note: true,
        createdAt: true,
        reporter: { select: { id: true, name: true, avatarUrl: true } },
      },
    });
  }

  usersByIds(ids: string[]) {
    if (ids.length === 0) return Promise.resolve([]);
    return this.prisma.user.findMany({
      where: { id: { in: ids } },
      select: {
        id: true,
        name: true,
        email: true,
        avatarUrl: true,
        role: true,
        createdAt: true,
        disabledAt: true,
      },
    });
  }

  /** Which of the given items still exist, by type. */
  async existing(targets: Array<{ targetType: ReportTargetType; targetId: string }>): Promise<Set<string>> {
    const idsOf = (type: ReportTargetType) =>
      targets.filter((t) => t.targetType === type).map((t) => t.targetId);
    const pick = async (ids: string[], find: (ids: string[]) => Promise<Array<{ id: string }>>) =>
      ids.length ? (await find(ids)).map((row) => row.id) : [];
    const select = { id: true } as const;
    const found = await Promise.all([
      pick(idsOf('post'), (ids) => this.prisma.post.findMany({ where: { id: { in: ids } }, select })),
      pick(idsOf('comment'), (ids) => this.prisma.comment.findMany({ where: { id: { in: ids } }, select })),
      pick(idsOf('user'), (ids) => this.prisma.user.findMany({ where: { id: { in: ids } }, select })),
      pick(idsOf('place'), (ids) => this.prisma.place.findMany({ where: { id: { in: ids } }, select })),
      pick(idsOf('journey'), (ids) => this.prisma.journey.findMany({ where: { id: { in: ids } }, select })),
      pick(idsOf('groupMessage'), (ids) =>
        this.prisma.groupMessage.findMany({ where: { id: { in: ids } }, select }),
      ),
    ]);
    return new Set(found.flat());
  }

  /** The group a reported message was sent in, for linking to its chat. */
  messageGroups(ids: string[]) {
    if (ids.length === 0) return Promise.resolve([]);
    return this.prisma.groupMessage.findMany({
      where: { id: { in: ids } },
      select: { id: true, group: { select: { id: true, name: true } } },
    });
  }

  /** Closes every open report on an item. Returns who reported it. */
  async close(
    db: Db,
    target: { targetType: ReportTargetType; targetId: string },
    change: { status: Exclude<ReportStatus, 'open'>; outcome: string; resolvedById: string },
  ): Promise<string[]> {
    const open = await db.report.findMany({
      where: { ...target, status: 'open' },
      select: { reporterId: true },
    });
    if (open.length === 0) return [];
    await db.report.updateMany({
      where: { ...target, status: 'open' },
      data: { ...change, resolvedAt: new Date() },
    });
    return open.map((row) => row.reporterId);
  }

  /** Open reports on an item: its author, the main reason and the latest text. */
  openSummary(target: { targetType: ReportTargetType; targetId: string }) {
    return this.prisma.report.findFirst({
      where: { ...target, status: 'open' },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      select: { authorId: true, reason: true, preview: true },
    });
  }

  /** Items per status, how fast reports were resolved lately and how many this month. */
  async summary(now: Date) {
    const rows = await this.prisma.$queryRaw<Array<{ status: ReportStatus; items: number }>>`
      SELECT status::text AS status, count(DISTINCT (target_type, target_id))::int AS items
      FROM reports GROUP BY status`;
    const monthAgo = new Date(now.getTime() - 30 * 86_400_000);
    const [stats] = await this.prisma.$queryRaw<
      Array<{ medianMinutes: number | null; resolvedThisMonth: number }>
    >`
      SELECT (percentile_cont(0.5) WITHIN GROUP (
                ORDER BY extract(epoch FROM resolved_at - created_at) / 60
              ) FILTER (WHERE resolved_at >= ${monthAgo}))::float AS "medianMinutes",
             count(DISTINCT (target_type, target_id)) FILTER (
               WHERE status = 'resolved' AND resolved_at >= date_trunc('month', now())
             )::int AS "resolvedThisMonth"
      FROM reports
      WHERE status <> 'open'`;
    const counts = { open: 0, resolved: 0, dismissed: 0 };
    for (const row of rows) counts[row.status] = row.items;
    return {
      counts,
      medianMinutesToResolve: stats?.medianMinutes ?? null,
      resolvedThisMonth: stats?.resolvedThisMonth ?? 0,
    };
  }
}
