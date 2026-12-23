import type { ActivityType, JourneyVisibility } from '../constants/enums.js';
import { Prisma, type Db, type PrismaClient } from '../db/prisma.js';

const miniUser = { select: { id: true, name: true, email: true, avatarUrl: true } } as const;

/** Where an uploaded photo is shown, found by the file's storage key in each image column. */
export interface UploadUsage {
  kind: 'avatar' | 'ride' | 'post' | 'group' | 'place' | 'review' | 'journey' | 'journeyStop' | 'banner';
  refId: string;
  label: string;
}

export interface UploadRow {
  id: string;
  storageKey: string;
  contentType: string;
  sizeBytes: number;
  purpose: string | null;
  createdAt: Date;
  ownerId: string;
  ownerName: string;
  ownerEmail: string;
  ownerAvatarUrl: string;
  usedKind: UploadUsage['kind'] | null;
  usedRefId: string | null;
  usedLabel: string | null;
}

export interface PulseTotals {
  activities: number;
  distanceKm: number;
  riders: number;
}

export interface PulseWeek {
  activities: number;
  lastWeekActivities: number;
  distanceKm: number;
  durationSec: number;
  elevationGainM: number;
}

export interface PulseLeaderRow {
  id: string;
  name: string;
  email: string;
  avatarUrl: string;
  distanceKm: number;
  activities: number;
}

/** Matches an image URL that points at this upload (`…/uploads/<key>`). */
const urlOf = (key: string) => `%/uploads/${key}`;

/**
 * Reads and removals for the superadmin moderation pages that have no rider
 * equivalent: everyone's journeys, group members and messages, the media
 * library and Pulse activity totals.
 */
export class ModerationRepository {
  constructor(private readonly prisma: PrismaClient) {}

  // --- Journeys ----------------------------------------------------------------------

  /** Public and followers-only journeys, newest first. Private journeys are never listed. */
  journeysPage(
    visibility: Exclude<JourneyVisibility, 'private'> | undefined,
    after: [Date, string] | null,
    limit: number,
  ) {
    return this.prisma.journey.findMany({
      where: {
        visibility: visibility ?? { in: ['public', 'followers'] },
        ...(after
          ? { OR: [{ createdAt: { lt: after[0] } }, { createdAt: after[0], id: { lt: after[1] } }] }
          : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
      include: { user: miniUser },
    });
  }

  /** A shared (not private) journey with its owner. */
  findSharedJourney(id: string, db: Db = this.prisma) {
    return db.journey.findFirst({
      where: { id, visibility: { not: 'private' } },
      include: { user: miniUser },
    });
  }

  journeyStops(journeyId: string) {
    return this.prisma.journeyStop.findMany({
      where: { journeyId },
      orderBy: [{ recordedAt: 'asc' }, { id: 'asc' }],
    });
  }

  async deleteJourney(id: string, db: Db = this.prisma): Promise<void> {
    await db.journey.deleteMany({ where: { id } });
  }

  async deleteJourneyStop(journeyId: string, stopId: string, db: Db = this.prisma) {
    const stop = await db.journeyStop.findFirst({ where: { id: stopId, journeyId } });
    if (!stop) return null;
    await db.journeyStop.deleteMany({ where: { id: stopId } });
    const total = await db.journeyStop.count({ where: { journeyId } });
    await db.journey.update({ where: { id: journeyId }, data: { stopCount: total } });
    return stop;
  }

  // --- Groups ------------------------------------------------------------------------

  /** A group message, optionally only if it was sent in [groupId]. */
  findGroupMessage(messageId: string, groupId: string | null, db: Db = this.prisma) {
    return db.groupMessage.findFirst({
      where: { id: messageId, ...(groupId ? { groupId } : {}) },
      select: { id: true, groupId: true, text: true, senderId: true, sender: { select: { name: true } } },
    });
  }

  async deleteGroupMessage(id: string, db: Db = this.prisma): Promise<void> {
    await db.groupMessage.deleteMany({ where: { id } });
  }

  findGroupMember(groupId: string, userId: string, db: Db = this.prisma) {
    return db.groupMember.findUnique({
      where: { groupId_userId: { groupId, userId } },
      select: { role: true, user: { select: { name: true } } },
    });
  }

  async deleteGroupMember(groupId: string, userId: string, db: Db = this.prisma): Promise<void> {
    await db.groupMember.deleteMany({ where: { groupId, userId } });
  }

  /** Open report counts per group message, for flagging them in the chat view. */
  async openReportCounts(targetType: 'groupMessage', ids: string[]): Promise<Map<string, number>> {
    if (ids.length === 0) return new Map();
    const rows = await this.prisma.report.groupBy({
      by: ['targetId'],
      where: { targetType, targetId: { in: ids }, status: 'open' },
      _count: { _all: true },
      orderBy: { targetId: 'asc' },
    });
    return new Map(
      rows.map((row) => [row.targetId, typeof row._count === 'object' ? (row._count._all ?? 0) : 0]),
    );
  }

  // --- Media -------------------------------------------------------------------------

  /**
   * Uploads newest first, each with the first place it is shown. Uploads keep
   * no link to what uses them, so every image column is searched for the
   * file's key; fine for a page of admin results.
   */
  uploadsPage(purpose: string | undefined, after: [Date, string] | null, limit: number) {
    const purposeFilter = purpose ? Prisma.sql`AND u.purpose = ${purpose}::upload_purpose` : Prisma.empty;
    const keyset = after
      ? Prisma.sql`AND (u.created_at, u.id) < (${after[0]}, ${after[1]}::uuid)`
      : Prisma.empty;
    return this.prisma.$queryRaw<UploadRow[]>`
      SELECT u.id, u.storage_key AS "storageKey", u.content_type AS "contentType", u.size_bytes AS "sizeBytes",
             u.purpose::text AS purpose, u.created_at AS "createdAt",
             o.id AS "ownerId", o.name AS "ownerName", o.email AS "ownerEmail", o.avatar_url AS "ownerAvatarUrl",
             used.kind AS "usedKind", used.ref_id AS "usedRefId", used.label AS "usedLabel"
      FROM uploads u
      JOIN users o ON o.id = u.owner_id
      LEFT JOIN LATERAL (${this.usageSql(Prisma.sql`'%/uploads/' || u.storage_key`)} LIMIT 1) used ON true
      WHERE true ${purposeFilter} ${keyset}
      ORDER BY u.created_at DESC, u.id DESC
      LIMIT ${limit + 1}`;
  }

  /** Every column that can hold an image URL, as (kind, ref_id, label) rows matching [pattern]. */
  private usageSql(pattern: Prisma.Sql) {
    return Prisma.sql`
      SELECT 'avatar' AS kind, x.id::text AS ref_id, x.name::text AS label FROM users x WHERE x.avatar_url LIKE ${pattern}
      UNION ALL SELECT 'post', p.id::text, left(p.text, 80) FROM posts p WHERE p.image_url LIKE ${pattern}
      UNION ALL SELECT 'ride', r.id::text, r.title::text FROM rides r WHERE r.image_url LIKE ${pattern}
      UNION ALL SELECT 'group', g.id::text, g.name::text FROM groups g WHERE g.cover_image_url LIKE ${pattern}
      UNION ALL SELECT 'place', pl.id::text, pl.name::text FROM places pl
        WHERE EXISTS (SELECT 1 FROM unnest(pl.photos) ph WHERE ph LIKE ${pattern})
      UNION ALL SELECT 'review', rv.id::text, pl.name::text FROM place_reviews rv JOIN places pl ON pl.id = rv.place_id
        WHERE EXISTS (SELECT 1 FROM unnest(rv.photos) ph WHERE ph LIKE ${pattern})
      UNION ALL SELECT 'journey', j.id::text, j.title::text FROM journeys j WHERE j.cover_url LIKE ${pattern}
      UNION ALL SELECT 'journeyStop', s.id::text, coalesce(s.title, s.place_name, j.title)::text
        FROM journey_stops s JOIN journeys j ON j.id = s.journey_id WHERE s.photo_url LIKE ${pattern}
      UNION ALL SELECT 'banner', b.id::text, b.title::text FROM banners b WHERE b.image_url LIKE ${pattern}`;
  }

  findUpload(id: string) {
    return this.prisma.upload.findUnique({
      where: { id },
      select: { id: true, storageKey: true, purpose: true, owner: { select: { id: true, name: true } } },
    });
  }

  async usagesOf(storageKey: string): Promise<UploadUsage[]> {
    const rows = await this.prisma.$queryRaw<
      Array<{ kind: UploadUsage['kind']; ref_id: string; label: string }>
    >`
      ${this.usageSql(Prisma.sql`${urlOf(storageKey)}`)}`;
    return rows.map((row) => ({ kind: row.kind, refId: row.ref_id, label: row.label }));
  }

  /**
   * Clears every reference to the file so nothing shows a broken image: single
   * image columns are emptied and the photo is taken out of photo lists.
   */
  async clearUploadReferences(db: Db, storageKey: string): Promise<void> {
    const pattern = urlOf(storageKey);
    await db.$executeRaw`UPDATE users SET avatar_url = '' WHERE avatar_url LIKE ${pattern}`;
    await db.$executeRaw`UPDATE posts SET image_url = NULL WHERE image_url LIKE ${pattern}`;
    await db.$executeRaw`UPDATE rides SET image_url = '' WHERE image_url LIKE ${pattern}`;
    await db.$executeRaw`UPDATE groups SET cover_image_url = NULL WHERE cover_image_url LIKE ${pattern}`;
    await db.$executeRaw`UPDATE journeys SET cover_url = NULL WHERE cover_url LIKE ${pattern}`;
    await db.$executeRaw`UPDATE journey_stops SET photo_url = NULL WHERE photo_url LIKE ${pattern}`;
    await db.$executeRaw`UPDATE banners SET image_url = NULL WHERE image_url LIKE ${pattern}`;
    await db.$executeRaw`
      UPDATE places SET photos = ARRAY(SELECT ph FROM unnest(photos) ph WHERE ph NOT LIKE ${pattern})
      WHERE EXISTS (SELECT 1 FROM unnest(photos) ph WHERE ph LIKE ${pattern})`;
    await db.$executeRaw`
      UPDATE place_reviews SET photos = ARRAY(SELECT ph FROM unnest(photos) ph WHERE ph NOT LIKE ${pattern})
      WHERE EXISTS (SELECT 1 FROM unnest(photos) ph WHERE ph LIKE ${pattern})`;
  }

  async deleteUpload(id: string, db: Db = this.prisma): Promise<void> {
    await db.upload.deleteMany({ where: { id } });
  }

  async uploadsSummary(now: Date) {
    const weekAgo = new Date(now.getTime() - 7 * 86_400_000);
    const [all, week] = await this.prisma.$transaction([
      this.prisma.upload.aggregate({ _count: { _all: true }, _sum: { sizeBytes: true } }),
      this.prisma.upload.count({ where: { createdAt: { gte: weekAgo } } }),
    ]);
    return { uploads: all._count._all, totalBytes: all._sum.sizeBytes ?? 0, last7Days: week };
  }

  // --- Pulse -------------------------------------------------------------------------

  async pulseTotals(): Promise<PulseTotals> {
    const [row] = await this.prisma.$queryRaw<PulseTotals[]>`
      SELECT count(*)::int AS activities,
             coalesce(sum(distance_km), 0)::float AS "distanceKm",
             count(DISTINCT user_id)::int AS riders
      FROM activities`;
    return row ?? { activities: 0, distanceKm: 0, riders: 0 };
  }

  /** The last 7 days, plus the activity count for the 7 days before, for the trend. */
  async pulseWeek(now: Date): Promise<PulseWeek> {
    const weekAgo = new Date(now.getTime() - 7 * 86_400_000);
    const twoWeeksAgo = new Date(now.getTime() - 14 * 86_400_000);
    const [row] = await this.prisma.$queryRaw<PulseWeek[]>`
      SELECT count(*) FILTER (WHERE start_time >= ${weekAgo})::int AS activities,
             count(*) FILTER (WHERE start_time < ${weekAgo})::int AS "lastWeekActivities",
             coalesce(sum(distance_km) FILTER (WHERE start_time >= ${weekAgo}), 0)::float AS "distanceKm",
             coalesce(sum(duration_sec) FILTER (WHERE start_time >= ${weekAgo}), 0)::bigint::float AS "durationSec",
             coalesce(sum(elevation_gain_m) FILTER (WHERE start_time >= ${weekAgo}), 0)::float AS "elevationGainM"
      FROM activities
      WHERE start_time >= ${twoWeeksAgo} AND start_time <= ${now}`;
    return row ?? { activities: 0, lastWeekActivities: 0, distanceKm: 0, durationSec: 0, elevationGainM: 0 };
  }

  pulseByType() {
    return this.prisma.$queryRaw<Array<{ type: ActivityType; count: number; distanceKm: number }>>`
      SELECT type::text AS type, count(*)::int AS count, coalesce(sum(distance_km), 0)::float AS "distanceKm"
      FROM activities GROUP BY type ORDER BY count(*) DESC`;
  }

  /**
   * Riders with the most distance this calendar month (UTC). Riders who turned
   * off "show riding stats" in the app are left out.
   */
  pulseLeaders(limit: number) {
    return this.prisma.$queryRaw<PulseLeaderRow[]>`
      SELECT u.id, u.name, u.email, u.avatar_url AS "avatarUrl",
             sum(a.distance_km)::float AS "distanceKm", count(*)::int AS activities
      FROM activities a
      JOIN users u ON u.id = a.user_id
      LEFT JOIN user_preferences p ON p.user_id = u.id
      WHERE a.start_time >= date_trunc('month', now())
        AND u.disabled_at IS NULL
        AND coalesce(p.show_riding_stats, true)
      GROUP BY u.id
      ORDER BY sum(a.distance_km) DESC, u.id
      LIMIT ${limit}`;
  }

  activitiesPage(after: [Date, string] | null, limit: number) {
    return this.prisma.activity.findMany({
      where: after
        ? { OR: [{ startTime: { lt: after[0] } }, { startTime: after[0], id: { lt: after[1] } }] }
        : {},
      orderBy: [{ startTime: 'desc' }, { id: 'desc' }],
      take: limit + 1,
      include: { user: miniUser },
    });
  }

  findActivity(id: string) {
    return this.prisma.activity.findUnique({
      where: { id },
      select: { id: true, type: true, distanceKm: true, user: { select: { id: true, name: true } } },
    });
  }

  async deleteActivity(id: string, db: Db = this.prisma): Promise<void> {
    await db.activity.deleteMany({ where: { id } });
  }
}
