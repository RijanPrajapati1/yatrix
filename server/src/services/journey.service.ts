import type { JourneyStopKind, JourneyVisibility } from '../constants/enums.js';
import type { UnitOfWork } from '../db/prisma.js';
import type {
  JourneyFields,
  JourneyPointRow,
  JourneyRecord,
  JourneyRepository,
  JourneyStopRecord,
  StopFields,
} from '../repositories/journey.repository.js';
import { JOURNEY_LIMITS } from '../schemas/journey.schema.js';
import { badRequest, conflict, notFound, unprocessable } from '../utils/errors.js';
import { decodeTimeCursor, pageLimit, timeCursor, toPage } from '../utils/pagination.js';
import { assertImageUrl, blankToNull } from '../utils/validation.js';

const JOURNEY_NOT_FOUND = () => notFound('This journey could not be found.', 'JOURNEY_NOT_FOUND');
const STOP_NOT_FOUND = () => notFound('This stop could not be found.', 'STOP_NOT_FOUND');

export function toJourney(row: JourneyRecord) {
  return {
    id: row.id,
    title: row.title,
    description: row.description,
    startDate: row.startDate,
    endDate: row.endDate,
    visibility: row.visibility,
    distanceKm: row.distanceKm,
    pointCount: row.pointCount,
    stopCount: row.stopCount,
    coverUrl: row.coverUrl,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  };
}

export function toStop(row: JourneyStopRecord) {
  return {
    id: row.id,
    journeyId: row.journeyId,
    kind: row.kind,
    title: row.title,
    text: row.text,
    photoUrl: row.photoUrl,
    placeName: row.placeName,
    lat: row.lat,
    lng: row.lng,
    recordedAt: row.recordedAt,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  };
}

export interface JourneyInput {
  id: string;
  title: string;
  description?: string;
  startDate: string;
  endDate?: string | null;
  visibility?: JourneyVisibility;
  distanceKm?: number;
  coverUrl?: string | null;
}

export type JourneyPatch = Partial<Omit<JourneyInput, 'id'>>;

export interface StopInput {
  id: string;
  kind: JourneyStopKind;
  title?: string | null;
  text?: string | null;
  photoUrl?: string | null;
  placeName?: string | null;
  lat?: number | null;
  lng?: number | null;
  recordedAt: string;
}

export type StopPatch = Partial<Omit<StopInput, 'id'>>;

export interface PointInput {
  seq: number;
  lat: number;
  lng: number;
  alt?: number;
  acc?: number;
  t: number;
}

function assertEndAfterStart(start: Date, end: Date | null | undefined) {
  if (end && end.getTime() < start.getTime())
    throw unprocessable('The journey cannot end before it starts.', 'JOURNEY_END_BEFORE_START');
}

function invalid(field: string, message: string) {
  return badRequest(`${field} ${message}`, 'VALIDATION_ERROR', [{ field, message }]);
}

/** Turns the fields the caller sent into column values; omitted fields stay out. */
function journeyFieldsFrom(input: JourneyPatch): Partial<JourneyFields> {
  const out: Partial<JourneyFields> = {};
  if (input.title !== undefined) out.title = input.title.trim();
  if (input.description !== undefined) out.description = input.description.trim();
  if (input.startDate !== undefined) out.startDate = new Date(input.startDate);
  if (input.endDate !== undefined) out.endDate = input.endDate === null ? null : new Date(input.endDate);
  if (input.visibility !== undefined) out.visibility = input.visibility;
  if (input.distanceKm !== undefined) out.distanceKm = input.distanceKm;
  if (input.coverUrl !== undefined) {
    const cover = blankToNull(input.coverUrl);
    if (cover) assertImageUrl(cover, 'coverUrl');
    out.coverUrl = cover;
  }
  return out;
}

/**
 * Applies the fields the caller sent on top of `base` (the stored stop, or
 * nothing for a new one), tidies the text and checks the rules of the kind.
 */
function resolveStop(base: StopFields | null, patch: StopPatch): StopFields {
  const text = (value: string | null | undefined, current: string | null) =>
    value === undefined ? current : blankToNull(value);
  const photoUrl = text(patch.photoUrl, base?.photoUrl ?? null);
  if (photoUrl) assertImageUrl(photoUrl, 'photoUrl');
  const kind = patch.kind ?? base?.kind;
  const recordedAt = patch.recordedAt !== undefined ? new Date(patch.recordedAt) : base?.recordedAt;
  if (!kind || !recordedAt) throw badRequest('kind and recordedAt are required.', 'VALIDATION_ERROR');
  const stop: StopFields = {
    kind,
    title: text(patch.title, base?.title ?? null),
    text: text(patch.text, base?.text ?? null),
    photoUrl,
    placeName: text(patch.placeName, base?.placeName ?? null),
    lat: patch.lat !== undefined ? patch.lat : (base?.lat ?? null),
    lng: patch.lng !== undefined ? patch.lng : (base?.lng ?? null),
    recordedAt,
  };
  if ((stop.lat === null) !== (stop.lng === null)) throw invalid('lat', 'and lng must be sent together');
  if (kind === 'note' && !stop.text) throw invalid('text', 'is required for a note');
  if (kind === 'photo' && !stop.photoUrl) throw invalid('photoUrl', 'is required for a photo');
  if (kind === 'place' && stop.lat === null) throw invalid('lat', 'and lng are required for a place');
  return stop;
}

/** Multi-day trips recorded on the phone and synced later: a route plus stops (notes, photos, places). */
export class JourneyService {
  constructor(
    private readonly uow: UnitOfWork,
    private readonly repo: JourneyRepository,
  ) {}

  /**
   * Idempotent by id: creates the journey, or updates the fields sent when the
   * caller already has it. The server-managed counters are never touched.
   */
  async upsert(userId: string, input: JourneyInput) {
    const fields = journeyFieldsFrom(input);
    const startDate = fields.startDate!;
    assertEndAfterStart(startDate, fields.endDate);
    const created = await this.repo.insertIfAbsent(userId, input.id, {
      title: fields.title!,
      description: fields.description ?? '',
      startDate,
      endDate: fields.endDate ?? null,
      visibility: fields.visibility ?? 'private',
      distanceKm: fields.distanceKm ?? 0,
      coverUrl: fields.coverUrl ?? null,
    });
    if (!created) {
      // The id exists. It is a repeat upload only if it is the caller's own.
      const existing = await this.repo.findOwned(userId, input.id);
      if (!existing) throw conflict('This journey id is already in use.', 'JOURNEY_ID_TAKEN');
      assertEndAfterStart(startDate, fields.endDate === undefined ? existing.endDate : fields.endDate);
      if (!(await this.repo.updateOwned(userId, input.id, fields)))
        throw conflict('This journey id is already in use.', 'JOURNEY_ID_TAKEN');
    }
    const row = await this.repo.findOwned(userId, input.id);
    if (!row) throw JOURNEY_NOT_FOUND(); // deleted a moment ago by another request
    return { journey: toJourney(row), created };
  }

  async update(userId: string, id: string, patch: JourneyPatch) {
    const existing = await this.repo.findOwned(userId, id);
    if (!existing) throw JOURNEY_NOT_FOUND();
    const fields = journeyFieldsFrom(patch);
    assertEndAfterStart(
      fields.startDate ?? existing.startDate,
      fields.endDate === undefined ? existing.endDate : fields.endDate,
    );
    if (!(await this.repo.updateOwned(userId, id, fields))) throw JOURNEY_NOT_FOUND();
    const row = await this.repo.findOwned(userId, id);
    if (!row) throw JOURNEY_NOT_FOUND();
    return toJourney(row);
  }

  async list(userId: string, query: { limit?: number; cursor?: string }) {
    const limit = pageLimit(query.limit);
    const rows = await this.repo.page(userId, decodeTimeCursor(query.cursor), limit);
    return toPage(rows, limit, (row) => timeCursor(row.startDate, row.id), toJourney);
  }

  /** The journey and its stops, for its owner or anyone allowed to read it. */
  async get(viewerId: string, id: string) {
    const row = await this.repo.findVisible(viewerId, id);
    if (!row) throw JOURNEY_NOT_FOUND();
    const stops = await this.repo.stops(id);
    return { ...toJourney(row), stops: stops.map(toStop) };
  }

  async remove(userId: string, id: string): Promise<void> {
    if (!(await this.repo.deleteOwned(userId, id))) throw JOURNEY_NOT_FOUND();
  }

  /** Idempotent: points whose seq is already stored are skipped. */
  async addPoints(userId: string, id: string, points: PointInput[]) {
    const rows: JourneyPointRow[] = points.map((p) => ({
      seq: p.seq,
      lat: p.lat,
      lng: p.lng,
      altitude: p.alt ?? 0,
      accuracy: p.acc ?? 0,
      recordedAt: new Date(p.t),
    }));
    return this.uow.run(async ({ db }) => {
      // The lock also serialises concurrent uploads, so pointCount never goes stale.
      if (!(await this.repo.lockOwned(db, userId, id))) throw JOURNEY_NOT_FOUND();
      const accepted = await this.repo.insertPoints(db, id, rows);
      const total = await this.repo.refreshPointCount(db, id);
      if (total > JOURNEY_LIMITS.maxPoints)
        throw unprocessable(
          `A journey can hold at most ${JOURNEY_LIMITS.maxPoints} route points.`,
          'TOO_MANY_POINTS',
        );
      return { accepted, total };
    });
  }

  async points(viewerId: string, id: string, query: { afterSeq?: number; limit?: number }) {
    if (!(await this.repo.findVisible(viewerId, id))) throw JOURNEY_NOT_FOUND();
    const limit = Math.min(
      Math.max(query.limit ?? JOURNEY_LIMITS.defaultPointsLimit, 1),
      JOURNEY_LIMITS.maxPointsLimit,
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
        t: p.recordedAt.getTime(),
      })),
      nextAfterSeq: hasMore ? page[page.length - 1]!.seq : null,
    };
  }

  /**
   * Idempotent by stop id within the journey: creates the stop, or updates the
   * fields sent when the journey already has it.
   */
  async upsertStop(userId: string, journeyId: string, input: StopInput) {
    const { id, ...patch } = input;
    return this.uow.run(async ({ db }) => {
      // The lock serialises stop changes, so stopCount and the cap stay exact.
      if (!(await this.repo.lockOwned(db, userId, journeyId))) throw JOURNEY_NOT_FOUND();
      const existing = await this.repo.findStop(journeyId, id, db);
      let created = false;
      if (existing) {
        await this.repo.updateStop(db, journeyId, id, resolveStop(existing, patch));
      } else {
        const fields = resolveStop(null, patch);
        if ((await db.journeyStop.count({ where: { journeyId } })) >= JOURNEY_LIMITS.maxStops)
          throw unprocessable(
            `A journey can hold at most ${JOURNEY_LIMITS.maxStops} stops.`,
            'TOO_MANY_STOPS',
          );
        created = await this.repo.insertStopIfAbsent(db, journeyId, id, fields);
        // Not inserted and not ours: the id belongs to a stop of another journey.
        if (!created) throw conflict('This stop id is already in use.', 'STOP_ID_TAKEN');
        await this.repo.refreshStopCount(db, journeyId);
      }
      const row = await this.repo.findStop(journeyId, id, db);
      if (!row) throw STOP_NOT_FOUND();
      return { stop: toStop(row), created };
    });
  }

  async updateStop(userId: string, journeyId: string, stopId: string, patch: StopPatch) {
    return this.uow.run(async ({ db }) => {
      if (!(await this.repo.lockOwned(db, userId, journeyId))) throw JOURNEY_NOT_FOUND();
      const existing = await this.repo.findStop(journeyId, stopId, db);
      if (!existing) throw STOP_NOT_FOUND();
      if (!(await this.repo.updateStop(db, journeyId, stopId, resolveStop(existing, patch))))
        throw STOP_NOT_FOUND();
      const row = await this.repo.findStop(journeyId, stopId, db);
      if (!row) throw STOP_NOT_FOUND();
      return toStop(row);
    });
  }

  async removeStop(userId: string, journeyId: string, stopId: string): Promise<void> {
    await this.uow.run(async ({ db }) => {
      if (!(await this.repo.lockOwned(db, userId, journeyId))) throw JOURNEY_NOT_FOUND();
      if (!(await this.repo.deleteStop(db, journeyId, stopId))) throw STOP_NOT_FOUND();
      await this.repo.refreshStopCount(db, journeyId);
    });
  }
}
