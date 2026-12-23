import type { ActivityType, JourneyVisibility } from '../constants/enums.js';
import type { TxContext, UnitOfWork } from '../db/prisma.js';
import type { ModerationRepository, UploadRow } from '../repositories/moderation.repository.js';
import { audit } from '../utils/audit.js';
import { conflict, notFound } from '../utils/errors.js';
import { decodeTimeCursor, pageLimit, timeCursor, toPage } from '../utils/pagination.js';
import type { FileStorage } from '../utils/storage.js';
import type { GroupService } from './group.service.js';
import { toStop } from './journey.service.js';
import type { NotificationService } from './notification.service.js';
import type { UploadPurpose } from './upload.service.js';
import type { Actor } from './ride.service.js';

const JOURNEY_NOT_FOUND = () => notFound('This journey could not be found.', 'JOURNEY_NOT_FOUND');

/**
 * Average speeds no one reaches on foot or by bike, used to flag activities
 * that were probably recorded in a car or with a broken GPS.
 */
const IMPLAUSIBLE_KMH: Record<ActivityType, number> = { walking: 12, running: 30, cycling: 80 };

const LEADERS = 5;

function toUploadDto(row: UploadRow, storage: FileStorage) {
  return {
    id: row.id,
    url: storage.publicUrl(row.storageKey),
    contentType: row.contentType,
    sizeBytes: row.sizeBytes,
    purpose: row.purpose as UploadPurpose | null,
    createdAt: row.createdAt,
    owner: { id: row.ownerId, name: row.ownerName, email: row.ownerEmail, avatarUrl: row.ownerAvatarUrl },
    usedIn: row.usedKind ? { kind: row.usedKind, id: row.usedRefId!, label: row.usedLabel ?? '' } : null,
  };
}

/**
 * Superadmin moderation beyond the rider-facing services: shared journeys,
 * group members and chat, the media library and Pulse activities. Every
 * removal is audited.
 */
export class ModerationService {
  constructor(
    private readonly uow: UnitOfWork,
    private readonly repo: ModerationRepository,
    private readonly groups: GroupService,
    private readonly notifications: NotificationService,
    private readonly storage: FileStorage,
  ) {}

  // --- Journeys ----------------------------------------------------------------------

  async journeys(query: {
    visibility?: Exclude<JourneyVisibility, 'private'>;
    limit?: number;
    cursor?: string;
  }) {
    const limit = pageLimit(query.limit);
    const rows = await this.repo.journeysPage(query.visibility, decodeTimeCursor(query.cursor), limit);
    return toPage(
      rows,
      limit,
      (row) => timeCursor(row.createdAt, row.id),
      (row) => ({
        id: row.id,
        title: row.title,
        description: row.description,
        visibility: row.visibility,
        startDate: row.startDate,
        endDate: row.endDate,
        distanceKm: row.distanceKm,
        stopCount: row.stopCount,
        coverUrl: row.coverUrl,
        createdAt: row.createdAt,
        owner: row.user,
      }),
    );
  }

  async journey(id: string) {
    const row = await this.repo.findSharedJourney(id);
    if (!row) throw JOURNEY_NOT_FOUND();
    const stops = await this.repo.journeyStops(id);
    return {
      id: row.id,
      title: row.title,
      description: row.description,
      visibility: row.visibility,
      startDate: row.startDate,
      endDate: row.endDate,
      distanceKm: row.distanceKm,
      stopCount: row.stopCount,
      coverUrl: row.coverUrl,
      createdAt: row.createdAt,
      owner: row.user,
      stops: stops.map(toStop),
    };
  }

  /** Deletes a shared journey with its route and stops, and tells its owner. */
  async removeJourney(admin: Actor, id: string): Promise<void> {
    await this.uow.run(async (ctx) => {
      await this.removeJourneyIn(ctx, admin, id);
    });
  }

  /** As [removeJourney], inside the caller's transaction (used when acting on a report). */
  async removeJourneyIn(ctx: TxContext, admin: Actor, id: string): Promise<void> {
    const journey = await this.repo.findSharedJourney(id, ctx.db);
    if (!journey) throw JOURNEY_NOT_FOUND();
    await this.repo.deleteJourney(id, ctx.db);
    await audit(ctx.db, {
      actorId: admin.id,
      action: 'journey.delete',
      targetType: 'journey',
      targetId: id,
      details: { title: journey.title, owner: journey.user.name },
    });
    await this.notifications.notify(ctx, {
      recipientId: journey.userId,
      type: 'moderation',
      title: 'Your journey was removed',
      body: `“${journey.title}” was removed by the Yatrix team because it breaks the community guidelines.`,
    });
  }

  async removeJourneyStop(admin: Actor, journeyId: string, stopId: string): Promise<void> {
    await this.uow.run(async ({ db }) => {
      const journey = await this.repo.findSharedJourney(journeyId, db);
      if (!journey) throw JOURNEY_NOT_FOUND();
      const stop = await this.repo.deleteJourneyStop(journeyId, stopId, db);
      if (!stop) throw notFound('This stop could not be found.', 'STOP_NOT_FOUND');
      await audit(db, {
        actorId: admin.id,
        action: 'journey.stop.delete',
        targetType: 'journey',
        targetId: journeyId,
        details: { title: journey.title, stop: stop.title ?? stop.placeName ?? stop.kind },
      });
    });
  }

  // --- Groups ------------------------------------------------------------------------

  group(admin: Actor, groupId: string) {
    return this.groups.get(groupId, admin.id);
  }

  groupMembers(groupId: string, query: { limit?: number; cursor?: string }) {
    return this.groups.members(groupId, query);
  }

  /** The group chat, newest page first, with open report counts per message. */
  async groupMessages(admin: Actor, groupId: string, query: { limit?: number; cursor?: string }) {
    const page = await this.groups.messages(groupId, admin.id, query);
    const reports = await this.repo.openReportCounts(
      'groupMessage',
      page.items.map((m) => m.id),
    );
    return { ...page, items: page.items.map((m) => ({ ...m, openReports: reports.get(m.id) ?? 0 })) };
  }

  async removeGroupMember(admin: Actor, groupId: string, userId: string): Promise<void> {
    await this.groups.get(groupId, admin.id); // 404s when the group is gone
    await this.uow.run(async ({ db }) => {
      const member = await this.repo.findGroupMember(groupId, userId, db);
      if (!member) throw notFound('This rider is not in the group.', 'NOT_A_MEMBER');
      if (member.role === 'owner')
        throw conflict('The owner cannot be removed. Remove the group instead.', 'CANNOT_REMOVE_OWNER');
      await this.repo.deleteGroupMember(groupId, userId, db);
      await audit(db, {
        actorId: admin.id,
        action: 'group.member.remove',
        targetType: 'group',
        targetId: groupId,
        details: { member: member.user.name },
      });
    });
  }

  async removeGroupMessage(admin: Actor, groupId: string | null, messageId: string): Promise<void> {
    await this.uow.run(async (ctx) => {
      await this.removeGroupMessageIn(ctx, admin, groupId, messageId);
    });
  }

  /** As [removeGroupMessage], inside the caller's transaction. [groupId] null skips the group check. */
  async removeGroupMessageIn(ctx: TxContext, admin: Actor, groupId: string | null, messageId: string) {
    const message = await this.repo.findGroupMessage(messageId, groupId, ctx.db);
    if (!message) throw notFound('This message could not be found.', 'MESSAGE_NOT_FOUND');
    await this.repo.deleteGroupMessage(messageId, ctx.db);
    await audit(ctx.db, {
      actorId: admin.id,
      action: 'group.message.delete',
      targetType: 'group',
      targetId: message.groupId,
      details: { sender: message.sender.name, text: message.text.slice(0, 120) },
    });
  }

  // --- Media -------------------------------------------------------------------------

  async uploads(query: { purpose?: string; limit?: number; cursor?: string }) {
    const limit = pageLimit(query.limit);
    const rows = await this.repo.uploadsPage(query.purpose, decodeTimeCursor(query.cursor), limit);
    return toPage(
      rows,
      limit,
      (row) => timeCursor(row.createdAt, row.id),
      (row) => toUploadDto(row, this.storage),
    );
  }

  uploadsSummary() {
    return this.repo.uploadsSummary(new Date());
  }

  /**
   * Deletes an uploaded photo everywhere: every reference to it is cleared, then
   * the record and the file go. The owner is not notified.
   */
  async removeUpload(admin: Actor, id: string): Promise<void> {
    const upload = await this.repo.findUpload(id);
    if (!upload) throw notFound('This upload could not be found.', 'UPLOAD_NOT_FOUND');
    const usages = await this.repo.usagesOf(upload.storageKey);
    await this.uow.run(async ({ db }) => {
      await this.repo.clearUploadReferences(db, upload.storageKey);
      await this.repo.deleteUpload(id, db);
      await audit(db, {
        actorId: admin.id,
        action: 'upload.delete',
        targetType: 'upload',
        targetId: id,
        details: {
          owner: upload.owner.name,
          purpose: upload.purpose,
          usedIn:
            usages
              .map((u) => `${u.kind}: ${u.label}`)
              .join('; ')
              .slice(0, 300) || null,
        },
      });
    });
    await this.storage.remove(upload.storageKey);
  }

  // --- Pulse -------------------------------------------------------------------------

  async pulse() {
    const now = new Date();
    const [totals, week, byType, leaders] = await Promise.all([
      this.repo.pulseTotals(),
      this.repo.pulseWeek(now),
      this.repo.pulseByType(),
      this.repo.pulseLeaders(LEADERS),
    ]);
    return {
      totals,
      week,
      byType,
      leaders: leaders.map((row) => ({
        user: { id: row.id, name: row.name, email: row.email, avatarUrl: row.avatarUrl },
        distanceKm: row.distanceKm,
        activities: row.activities,
      })),
    };
  }

  async activities(query: { limit?: number; cursor?: string }) {
    const limit = pageLimit(query.limit);
    const rows = await this.repo.activitiesPage(decodeTimeCursor(query.cursor), limit);
    return toPage(
      rows,
      limit,
      (row) => timeCursor(row.startTime, row.id),
      (row) => ({
        id: row.id,
        type: row.type,
        startTime: row.startTime,
        durationSec: row.durationSec,
        distanceKm: row.distanceKm,
        avgSpeedKmh: row.avgSpeedKmh,
        maxSpeedKmh: row.maxSpeedKmh,
        elevationGainM: row.elevationGainM,
        looksWrong: row.avgSpeedKmh > IMPLAUSIBLE_KMH[row.type],
        user: row.user,
      }),
    );
  }

  async removeActivity(admin: Actor, id: string): Promise<void> {
    const activity = await this.repo.findActivity(id);
    if (!activity) throw notFound('This activity could not be found.', 'ACTIVITY_NOT_FOUND');
    await this.uow.run(async ({ db }) => {
      await this.repo.deleteActivity(id, db);
      await audit(db, {
        actorId: admin.id,
        action: 'activity.delete',
        targetType: 'activity',
        targetId: id,
        details: { rider: activity.user.name, type: activity.type, distanceKm: activity.distanceKm },
      });
    });
  }
}
