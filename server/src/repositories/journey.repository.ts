import type { JourneyStopKind, JourneyVisibility } from '../constants/enums.js';
import type { Db, Prisma, PrismaClient } from '../db/prisma.js';

export type JourneyRecord = Prisma.JourneyGetPayload<object>;
export type JourneyStopRecord = Prisma.JourneyStopGetPayload<object>;

/** Everything a journey stores that the app sends (id, owner and counters excluded). */
export interface JourneyFields {
  title: string;
  description: string;
  startDate: Date;
  endDate: Date | null;
  visibility: JourneyVisibility;
  distanceKm: number;
  coverUrl: string | null;
}

export interface StopFields {
  kind: JourneyStopKind;
  title: string | null;
  text: string | null;
  photoUrl: string | null;
  placeName: string | null;
  lat: number | null;
  lng: number | null;
  recordedAt: Date;
}

export interface JourneyPointRow {
  seq: number;
  lat: number;
  lng: number;
  altitude: number;
  accuracy: number;
  recordedAt: Date;
}

/**
 * Owner-scoped methods take the owner's id: other people's journeys simply do
 * not exist there. `findVisible` is the only read that lets other people in.
 */
export class JourneyRepository {
  constructor(private readonly prisma: PrismaClient) {}

  findOwned(userId: string, id: string, db: Db = this.prisma) {
    return db.journey.findFirst({ where: { id, userId } });
  }

  /**
   * The journey if the viewer may read it: they own it, it is public, or it is
   * for followers and they follow the owner. Journeys of disabled accounts are
   * hidden from everyone but the owner.
   */
  findVisible(viewerId: string, id: string) {
    return this.prisma.journey.findFirst({
      where: {
        id,
        OR: [
          { userId: viewerId },
          { visibility: 'public', user: { disabledAt: null } },
          {
            visibility: 'followers',
            user: { disabledAt: null, followers: { some: { followerId: viewerId } } },
          },
        ],
      },
    });
  }

  /** Inserts the journey unless the id already exists (anywhere). Returns whether it was inserted. */
  async insertIfAbsent(userId: string, id: string, data: JourneyFields): Promise<boolean> {
    const { count } = await this.prisma.journey.createMany({
      data: [{ id, userId, ...data }],
      skipDuplicates: true,
    });
    return count > 0;
  }

  /** Updates the caller's own journey; returns false when it is not theirs (or missing). */
  async updateOwned(userId: string, id: string, data: Partial<JourneyFields>): Promise<boolean> {
    const { count } = await this.prisma.journey.updateMany({ where: { id, userId }, data });
    return count > 0;
  }

  /** Newest first, keyset-paginated on (startDate, id). */
  page(userId: string, after: [Date, string] | null, limit: number) {
    return this.prisma.journey.findMany({
      where: {
        userId,
        ...(after
          ? { OR: [{ startDate: { lt: after[0] } }, { startDate: after[0], id: { lt: after[1] } }] }
          : {}),
      },
      orderBy: [{ startDate: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });
  }

  async deleteOwned(userId: string, id: string): Promise<boolean> {
    const { count } = await this.prisma.journey.deleteMany({ where: { id, userId } });
    return count > 0;
  }

  /**
   * Locks the caller's journey row until the transaction ends, so concurrent
   * point or stop uploads for it run one after the other. Returns false if it is not theirs.
   */
  async lockOwned(db: Db, userId: string, id: string): Promise<boolean> {
    const rows = await db.$queryRaw<Array<{ id: string }>>`
      SELECT id FROM journeys WHERE id = ${id}::uuid AND user_id = ${userId}::uuid FOR UPDATE`;
    return rows.length > 0;
  }

  /** Inserts points, skipping (journeyId, seq) pairs that already exist. Returns how many were new. */
  async insertPoints(db: Db, journeyId: string, points: JourneyPointRow[]): Promise<number> {
    const { count } = await db.journeyPoint.createMany({
      data: points.map((point) => ({ journeyId, ...point })),
      skipDuplicates: true,
    });
    return count;
  }

  /** Recounts the stored points and saves the number on the journey. */
  async refreshPointCount(db: Db, journeyId: string): Promise<number> {
    const total = await db.journeyPoint.count({ where: { journeyId } });
    await db.journey.update({ where: { id: journeyId }, data: { pointCount: total } });
    return total;
  }

  points(journeyId: string, afterSeq: number, limit: number) {
    return this.prisma.journeyPoint.findMany({
      where: { journeyId, seq: { gt: afterSeq } },
      orderBy: { seq: 'asc' },
      take: limit + 1,
    });
  }

  stops(journeyId: string) {
    return this.prisma.journeyStop.findMany({
      where: { journeyId },
      orderBy: [{ recordedAt: 'asc' }, { id: 'asc' }],
    });
  }

  findStop(journeyId: string, stopId: string, db: Db = this.prisma) {
    return db.journeyStop.findFirst({ where: { id: stopId, journeyId } });
  }

  /** Inserts the stop unless the id already exists (in any journey). Returns whether it was inserted. */
  async insertStopIfAbsent(db: Db, journeyId: string, id: string, data: StopFields): Promise<boolean> {
    const { count } = await db.journeyStop.createMany({
      data: [{ id, journeyId, ...data }],
      skipDuplicates: true,
    });
    return count > 0;
  }

  /** Updates a stop of this journey; returns false when the journey has no such stop. */
  async updateStop(db: Db, journeyId: string, id: string, data: Partial<StopFields>): Promise<boolean> {
    const { count } = await db.journeyStop.updateMany({ where: { id, journeyId }, data });
    return count > 0;
  }

  async deleteStop(db: Db, journeyId: string, id: string): Promise<boolean> {
    const { count } = await db.journeyStop.deleteMany({ where: { id, journeyId } });
    return count > 0;
  }

  /** Recounts the stops and saves the number on the journey. */
  async refreshStopCount(db: Db, journeyId: string): Promise<number> {
    const total = await db.journeyStop.count({ where: { journeyId } });
    await db.journey.update({ where: { id: journeyId }, data: { stopCount: total } });
    return total;
  }
}
