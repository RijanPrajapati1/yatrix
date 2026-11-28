import type { ActivityType } from '../constants/enums.js';
import type { UnitOfWork } from '../db/prisma.js';
import type {
  ActivityFields,
  ActivityRecord,
  ActivityRepository,
  PointRow,
} from '../repositories/activity.repository.js';
import { ACTIVITY_LIMITS } from '../schemas/activity.schema.js';
import { conflict, notFound, unprocessable } from '../utils/errors.js';
import { decodeTimeCursor, pageLimit, timeCursor, toPage } from '../utils/pagination.js';

const ACTIVITY_NOT_FOUND = () => notFound('This activity could not be found.', 'ACTIVITY_NOT_FOUND');

export function toActivity(row: ActivityRecord) {
  return {
    id: row.id,
    type: row.type,
    startTime: row.startTime,
    endTime: row.endTime,
    durationSec: row.durationSec,
    distanceKm: row.distanceKm,
    avgSpeedKmh: row.avgSpeedKmh,
    maxSpeedKmh: row.maxSpeedKmh,
    avgPaceMinKm: row.avgPaceMinKm,
    steps: row.steps,
    calories: row.calories,
    elevationGainM: row.elevationGainM,
    pointCount: row.pointCount,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  };
}

export interface ActivityInput {
  id: string;
  type: ActivityType;
  startTime: string;
  endTime?: string | null;
  durationSec: number;
  distanceKm: number;
  avgSpeedKmh: number;
  maxSpeedKmh: number;
  avgPaceMinKm?: number | null;
  steps?: number | null;
  calories: number;
  elevationGainM: number;
}

export type ActivityPatch = Partial<Omit<ActivityInput, 'id'>>;

export interface PointInput {
  seq: number;
  lat: number;
  lng: number;
  alt?: number;
  acc?: number;
  spd?: number;
  hdg?: number;
  t: number;
}

function assertEndAfterStart(start: Date, end: Date | null | undefined) {
  if (end && end.getTime() < start.getTime())
    throw unprocessable('The activity cannot end before it starts.', 'ACTIVITY_END_BEFORE_START');
}

/** Tracked workouts recorded on the phone and synced later. Everything is scoped to the caller. */
export class ActivityService {
  constructor(
    private readonly uow: UnitOfWork,
    private readonly repo: ActivityRepository,
  ) {}

  /** Idempotent by id: creates the activity, or updates its stats when the caller already has it. */
  async upsert(userId: string, input: ActivityInput) {
    const startTime = new Date(input.startTime);
    const endTime = input.endTime ? new Date(input.endTime) : null;
    assertEndAfterStart(startTime, endTime);
    const fields: ActivityFields = {
      type: input.type,
      startTime,
      endTime,
      durationSec: input.durationSec,
      distanceKm: input.distanceKm,
      avgSpeedKmh: input.avgSpeedKmh,
      maxSpeedKmh: input.maxSpeedKmh,
      avgPaceMinKm: input.avgPaceMinKm ?? null,
      steps: input.steps ?? null,
      calories: input.calories,
      elevationGainM: input.elevationGainM,
    };
    const created = await this.repo.insertIfAbsent(userId, input.id, fields);
    // Not inserted: the id exists. It is a repeat upload only if it is the caller's own.
    if (!created && !(await this.repo.updateOwned(userId, input.id, fields)))
      throw conflict('This activity id is already in use.', 'ACTIVITY_ID_TAKEN');
    const row = await this.repo.findOwned(userId, input.id);
    if (!row) throw ACTIVITY_NOT_FOUND(); // deleted a moment ago by another request
    return { activity: toActivity(row), created };
  }

  async update(userId: string, id: string, patch: ActivityPatch) {
    const existing = await this.repo.findOwned(userId, id);
    if (!existing) throw ACTIVITY_NOT_FOUND();
    const startTime = patch.startTime !== undefined ? new Date(patch.startTime) : existing.startTime;
    const endTime =
      patch.endTime === undefined
        ? existing.endTime
        : patch.endTime === null
          ? null
          : new Date(patch.endTime);
    assertEndAfterStart(startTime, endTime);
    const { startTime: _s, endTime: _e, ...rest } = patch;
    const data: Partial<ActivityFields> = {
      ...rest,
      ...(patch.startTime !== undefined ? { startTime } : {}),
      ...(patch.endTime !== undefined ? { endTime } : {}),
    };
    if (!(await this.repo.updateOwned(userId, id, data))) throw ACTIVITY_NOT_FOUND();
    const row = await this.repo.findOwned(userId, id);
    if (!row) throw ACTIVITY_NOT_FOUND();
    return toActivity(row);
  }

  async list(userId: string, query: { type?: ActivityType; limit?: number; cursor?: string }) {
    const limit = pageLimit(query.limit);
    const rows = await this.repo.page(
      userId,
      query.type ? { type: query.type } : {},
      decodeTimeCursor(query.cursor),
      limit,
    );
    return toPage(rows, limit, (row) => timeCursor(row.startTime, row.id), toActivity);
  }

  async get(userId: string, id: string) {
    const row = await this.repo.findOwned(userId, id);
    if (!row) throw ACTIVITY_NOT_FOUND();
    return toActivity(row);
  }

  async remove(userId: string, id: string): Promise<void> {
    if (!(await this.repo.deleteOwned(userId, id))) throw ACTIVITY_NOT_FOUND();
  }

  /** Idempotent: points whose seq is already stored are skipped. */
  async addPoints(userId: string, id: string, points: PointInput[]) {
    const rows: PointRow[] = points.map((p) => ({
      seq: p.seq,
      lat: p.lat,
      lng: p.lng,
      altitude: p.alt ?? 0,
      accuracy: p.acc ?? 0,
      speed: p.spd ?? 0,
      heading: p.hdg ?? 0,
      recordedAt: new Date(p.t),
    }));
    return this.uow.run(async ({ db }) => {
      // The lock also serialises concurrent uploads, so pointCount never goes stale.
      if (!(await this.repo.lockOwned(db, userId, id))) throw ACTIVITY_NOT_FOUND();
      const accepted = await this.repo.insertPoints(db, id, rows);
      const total = await this.repo.refreshPointCount(db, id);
      if (total > ACTIVITY_LIMITS.maxPoints)
        throw unprocessable(
          `An activity can hold at most ${ACTIVITY_LIMITS.maxPoints} GPS points.`,
          'TOO_MANY_POINTS',
        );
      return { accepted, total };
    });
  }

  async points(userId: string, id: string, query: { afterSeq?: number; limit?: number }) {
    if (!(await this.repo.findOwned(userId, id))) throw ACTIVITY_NOT_FOUND();
    const limit = Math.min(
      Math.max(query.limit ?? ACTIVITY_LIMITS.defaultPointsLimit, 1),
      ACTIVITY_LIMITS.maxPointsLimit,
    );
    const rows = await this.repo.points(id, query.afterSeq ?? -1, limit);
    const hasMore = rows.length > limit;
    const page = hasMore ? rows.slice(0, limit) : rows;
    return {
      items: page.map((p) => ({
        seq: p.seq,
        lat: p.lat,
        lng: p.lng,
        alt: p.altitude,
        acc: p.accuracy,
        spd: p.speed,
        hdg: p.heading,
        t: p.recordedAt.getTime(),
      })),
      nextAfterSeq: hasMore ? page[page.length - 1]!.seq : null,
    };
  }
}
