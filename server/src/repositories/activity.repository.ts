import type { ActivityType } from '../constants/enums.js';
import type { Db, Prisma, PrismaClient } from '../db/prisma.js';

export type ActivityRecord = Prisma.ActivityGetPayload<object>;

/** Everything an activity stores that the app sends (id and owner excluded). */
export interface ActivityFields {
  type: ActivityType;
  startTime: Date;
  endTime: Date | null;
  durationSec: number;
  distanceKm: number;
  avgSpeedKmh: number;
  maxSpeedKmh: number;
  avgPaceMinKm: number | null;
  steps: number | null;
  calories: number;
  elevationGainM: number;
}

export interface PointRow {
  seq: number;
  lat: number;
  lng: number;
  altitude: number;
  accuracy: number;
  speed: number;
  heading: number;
  recordedAt: Date;
}

/** Every method takes the owner's id: other people's activities simply do not exist here. */
export class ActivityRepository {
  constructor(private readonly prisma: PrismaClient) {}

  findOwned(userId: string, id: string, db: Db = this.prisma) {
    return db.activity.findFirst({ where: { id, userId } });
  }

  /** Inserts the activity unless the id already exists (anywhere). Returns whether it was inserted. */
  async insertIfAbsent(userId: string, id: string, data: ActivityFields): Promise<boolean> {
    const { count } = await this.prisma.activity.createMany({
      data: [{ id, userId, ...data }],
      skipDuplicates: true,
    });
    return count > 0;
  }

  /** Updates the caller's own activity; returns false when it is not theirs (or missing). */
  async updateOwned(userId: string, id: string, data: Partial<ActivityFields>): Promise<boolean> {
    const { count } = await this.prisma.activity.updateMany({ where: { id, userId }, data });
    return count > 0;
  }

  /** Newest first, keyset-paginated on (startTime, id). */
  page(userId: string, filter: { type?: ActivityType }, after: [Date, string] | null, limit: number) {
    return this.prisma.activity.findMany({
      where: {
        userId,
        ...(filter.type ? { type: filter.type } : {}),
        ...(after
          ? { OR: [{ startTime: { lt: after[0] } }, { startTime: after[0], id: { lt: after[1] } }] }
          : {}),
      },
      orderBy: [{ startTime: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });
  }

  async deleteOwned(userId: string, id: string): Promise<boolean> {
    const { count } = await this.prisma.activity.deleteMany({ where: { id, userId } });
    return count > 0;
  }

  /**
   * Locks the caller's activity row until the transaction ends, so concurrent
   * point uploads for it run one after the other. Returns false if it is not theirs.
   */
  async lockOwned(db: Db, userId: string, id: string): Promise<boolean> {
    const rows = await db.$queryRaw<Array<{ id: string }>>`
      SELECT id FROM activities WHERE id = ${id}::uuid AND user_id = ${userId}::uuid FOR UPDATE`;
    return rows.length > 0;
  }

  /** Inserts points, skipping (activityId, seq) pairs that already exist. Returns how many were new. */
  async insertPoints(db: Db, activityId: string, points: PointRow[]): Promise<number> {
    const { count } = await db.activityPoint.createMany({
      data: points.map((point) => ({ activityId, ...point })),
      skipDuplicates: true,
    });
    return count;
  }

  /** Recounts the stored points and saves the number on the activity. */
  async refreshPointCount(db: Db, activityId: string): Promise<number> {
    const total = await db.activityPoint.count({ where: { activityId } });
    await db.activity.update({ where: { id: activityId }, data: { pointCount: total } });
    return total;
  }

  points(activityId: string, afterSeq: number, limit: number) {
    return this.prisma.activityPoint.findMany({
      where: { activityId, seq: { gt: afterSeq } },
      orderBy: { seq: 'asc' },
      take: limit + 1,
    });
  }
}
