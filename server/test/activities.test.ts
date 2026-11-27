import { randomUUID } from 'node:crypto';
import type { InjectOptions } from 'fastify';
import { describe, expect, it } from 'vitest';
import { useTestApp } from './helpers/context.js';
import { registerUser, type TestUser } from './helpers/factories.js';

const ctx = useTestApp();
const inject = (options: InjectOptions) => ctx.app.inject(options);

function activityBody(overrides: Record<string, unknown> = {}) {
  return {
    id: randomUUID(),
    type: 'running',
    startTime: '2026-11-01T06:00:00.000Z',
    endTime: '2026-11-01T06:30:00.000Z',
    durationSec: 1800,
    distanceKm: 5.2,
    avgSpeedKmh: 10.4,
    maxSpeedKmh: 14.1,
    avgPaceMinKm: 5.77,
    steps: 6400,
    calories: 320.5,
    elevationGainM: 42,
    ...overrides,
  };
}

async function save(user: TestUser, overrides: Record<string, unknown> = {}) {
  const body = activityBody(overrides);
  const res = await inject({
    method: 'POST',
    url: '/api/v1/activities',
    headers: user.headers,
    payload: body,
  });
  expect(res.statusCode, res.body).toBe(201);
  return res.json() as ReturnType<typeof activityBody> & { pointCount: number };
}

function points(from: number, count: number) {
  return Array.from({ length: count }, (_, i) => ({
    seq: from + i,
    lat: 27.7 + (from + i) * 0.0001,
    lng: 85.3,
    alt: 1300,
    acc: 5,
    spd: 2.5,
    hdg: 90,
    t: Date.UTC(2026, 10, 1, 6, 0, 0) + (from + i) * 1000,
  }));
}

const uploadPoints = (user: TestUser, id: string, body: unknown) =>
  inject({
    method: 'POST',
    url: `/api/v1/activities/${id}/points`,
    headers: user.headers,
    payload: body as object,
  });

describe('activities', () => {
  it('requires authentication on every route', async () => {
    const id = randomUUID();
    for (const [method, url] of [
      ['POST', '/api/v1/activities'],
      ['GET', '/api/v1/activities'],
      ['GET', `/api/v1/activities/${id}`],
      ['PATCH', `/api/v1/activities/${id}`],
      ['DELETE', `/api/v1/activities/${id}`],
      ['POST', `/api/v1/activities/${id}/points`],
      ['GET', `/api/v1/activities/${id}/points`],
    ] as const) {
      const res = await inject({
        method,
        url,
        payload: method === 'GET' || method === 'DELETE' ? undefined : {},
      });
      expect(res.statusCode, `${method} ${url}`).toBe(401);
    }
  });

  it('creates an activity once (201) and updates it on a repeat upload (200)', async () => {
    const rider = await registerUser(ctx.app);
    const body = activityBody({ steps: null, avgPaceMinKm: undefined, endTime: undefined });
    const first = await inject({
      method: 'POST',
      url: '/api/v1/activities',
      headers: rider.headers,
      payload: body,
    });
    expect(first.statusCode, first.body).toBe(201);
    expect(first.json()).toMatchObject({
      id: body.id,
      type: 'running',
      endTime: null,
      steps: null,
      avgPaceMinKm: null,
      pointCount: 0,
      distanceKm: 5.2,
    });

    const again = await inject({
      method: 'POST',
      url: '/api/v1/activities',
      headers: rider.headers,
      payload: { ...body, distanceKm: 6, endTime: '2026-11-01T06:40:00.000Z', steps: 7000 },
    });
    expect(again.statusCode, again.body).toBe(200);
    expect(again.json()).toMatchObject({ id: body.id, distanceKm: 6, steps: 7000 });
    expect(again.json().createdAt).toBe(first.json().createdAt);
    expect(await ctx.prisma.activity.count()).toBe(1);

    const identical = await inject({
      method: 'POST',
      url: '/api/v1/activities',
      headers: rider.headers,
      payload: body,
    });
    expect(identical.statusCode).toBe(200);
  });

  it('keeps 0 and null apart, and never lets the body choose the owner', async () => {
    const rider = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const zero = await save(rider, { steps: 0, avgPaceMinKm: 0, userId: other.id });
    expect(zero).toMatchObject({ steps: 0, avgPaceMinKm: 0 });
    expect(await ctx.prisma.activity.count({ where: { id: zero.id, userId: rider.id } })).toBe(1);
    const none = await save(rider, { steps: null, avgPaceMinKm: null, endTime: null });
    expect(none).toMatchObject({ steps: null, avgPaceMinKm: null, endTime: null });
  });

  it('handles simultaneous uploads of the same id without duplicates or errors', async () => {
    const rider = await registerUser(ctx.app);
    const body = activityBody();
    const results = await Promise.all(
      Array.from({ length: 6 }, () =>
        inject({ method: 'POST', url: '/api/v1/activities', headers: rider.headers, payload: body }),
      ),
    );
    expect(results.map((r) => r.statusCode).sort()).toEqual([200, 200, 200, 200, 200, 201]);
    expect(await ctx.prisma.activity.count()).toBe(1);
  });

  it('rejects an id that belongs to another rider without exposing it', async () => {
    const owner = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const mine = await save(owner, { distanceKm: 3 });
    const res = await inject({
      method: 'POST',
      url: '/api/v1/activities',
      headers: other.headers,
      payload: activityBody({ id: mine.id, distanceKm: 99 }),
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('ACTIVITY_ID_TAKEN');
    expect(res.body).not.toContain(owner.id);
    const stored = await ctx.prisma.activity.findUniqueOrThrow({ where: { id: mine.id } });
    expect(stored).toMatchObject({ userId: owner.id, distanceKm: 3 });
  });

  it('validates the body', async () => {
    const rider = await registerUser(ctx.app);
    const bad: Array<[string, Record<string, unknown>]> = [
      ['negative distance', { distanceKm: -1 }],
      ['distance over the cap', { distanceKm: 5001 }],
      ['negative duration', { durationSec: -5 }],
      ['fractional duration', { durationSec: 10.5 }],
      ['unknown type', { type: 'swimming' }],
      ['id not a uuid', { id: 'abc' }],
      ['bad startTime', { startTime: 'yesterday' }],
      ['negative steps', { steps: -1 }],
      ['negative calories', { calories: -1 }],
    ];
    for (const [name, overrides] of bad) {
      const res = await inject({
        method: 'POST',
        url: '/api/v1/activities',
        headers: rider.headers,
        payload: activityBody(overrides),
      });
      expect(res.statusCode, name).toBe(400);
      expect(res.json().error.code, name).toBe('VALIDATION_ERROR');
    }
    const { id: _omit, ...noId } = activityBody();
    const missing = await inject({
      method: 'POST',
      url: '/api/v1/activities',
      headers: rider.headers,
      payload: noId,
    });
    expect(missing.statusCode).toBe(400);

    const backwards = await inject({
      method: 'POST',
      url: '/api/v1/activities',
      headers: rider.headers,
      payload: activityBody({ endTime: '2026-11-01T05:00:00.000Z' }),
    });
    expect(backwards.statusCode).toBe(422);
    expect(backwards.json().error.code).toBe('ACTIVITY_END_BEFORE_START');
    expect(await ctx.prisma.activity.count()).toBe(0);
  });

  it('uploads points idempotently and keeps pointCount in step', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);

    const first = await uploadPoints(rider, id, { points: points(0, 5) });
    expect(first.statusCode, first.body).toBe(200);
    expect(first.json()).toEqual({ accepted: 5, total: 5 });

    const repeat = await uploadPoints(rider, id, { points: points(0, 5) });
    expect(repeat.json()).toEqual({ accepted: 0, total: 5 });

    const overlap = await uploadPoints(rider, id, { points: points(3, 4) });
    expect(overlap.json()).toEqual({ accepted: 2, total: 7 });

    // The same seq twice inside one batch is stored once.
    const dup = await uploadPoints(rider, id, { points: [...points(7, 1), ...points(7, 1)] });
    expect(dup.json()).toEqual({ accepted: 1, total: 8 });

    expect(await ctx.prisma.activityPoint.count({ where: { activityId: id } })).toBe(8);
    const detail = await inject({ method: 'GET', url: `/api/v1/activities/${id}`, headers: rider.headers });
    expect(detail.json().pointCount).toBe(8);

    // Re-sending the activity stats does not reset the point count.
    const resync = await inject({
      method: 'POST',
      url: '/api/v1/activities',
      headers: rider.headers,
      payload: activityBody({ id, distanceKm: 7 }),
    });
    expect(resync.json()).toMatchObject({ distanceKm: 7, pointCount: 8 });
  });

  it('survives parallel point uploads with a correct total', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    await Promise.all(
      [0, 50, 100, 25, 0].map((from) => uploadPoints(rider, id, { points: points(from, 50) })),
    );
    const detail = await inject({ method: 'GET', url: `/api/v1/activities/${id}`, headers: rider.headers });
    expect(detail.json().pointCount).toBe(150);
  });

  it('validates points', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const p = points(0, 1)[0]!;
    const cases: Array<[string, unknown]> = [
      ['empty batch', { points: [] }],
      ['more than 1000 points', { points: points(0, 1001) }],
      ['lat above 90', { points: [{ ...p, lat: 90.5 }] }],
      ['lat below -90', { points: [{ ...p, lat: -91 }] }],
      ['lng above 180', { points: [{ ...p, lng: 181 }] }],
      ['negative seq', { points: [{ ...p, seq: -1 }] }],
      ['fractional seq', { points: [{ ...p, seq: 1.5 }] }],
      ['time as a string', { points: [{ ...p, t: '2026-11-01T06:00:00Z' }] }],
      ['missing time', { points: [{ seq: 0, lat: 1, lng: 1 }] }],
      ['no points key', {}],
    ];
    for (const [name, body] of cases) {
      const res = await uploadPoints(rider, id, body);
      expect(res.statusCode, name).toBe(400);
    }
    const max = await uploadPoints(rider, id, { points: points(0, 1000) });
    expect(max.statusCode, max.body).toBe(200);
    expect(max.json()).toEqual({ accepted: 1000, total: 1000 });
    // Optional sensor fields default to 0.
    const bare = await uploadPoints(rider, id, {
      points: [{ seq: 5000, lat: 1, lng: 2, t: 1_700_000_000_000 }],
    });
    expect(bare.statusCode, bare.body).toBe(200);
    const stored = await ctx.prisma.activityPoint.findUniqueOrThrow({
      where: { activityId_seq: { activityId: id, seq: 5000 } },
    });
    expect(stored).toMatchObject({ altitude: 0, accuracy: 0, speed: 0, heading: 0 });
  });

  it('pages points by seq and returns them in the upload shape', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    // Uploaded out of order on purpose.
    await uploadPoints(rider, id, { points: points(5, 5) });
    await uploadPoints(rider, id, { points: points(0, 5) });

    const all = await inject({
      method: 'GET',
      url: `/api/v1/activities/${id}/points`,
      headers: rider.headers,
    });
    expect(all.statusCode).toBe(200);
    expect(all.json().items.map((x: { seq: number }) => x.seq)).toEqual([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
    expect(all.json().nextAfterSeq).toBeNull();
    expect(all.json().items[0]).toEqual(points(0, 1)[0]);

    const page1 = (
      await inject({ method: 'GET', url: `/api/v1/activities/${id}/points?limit=4`, headers: rider.headers })
    ).json();
    expect(page1.items.map((x: { seq: number }) => x.seq)).toEqual([0, 1, 2, 3]);
    expect(page1.nextAfterSeq).toBe(3);
    const page2 = (
      await inject({
        method: 'GET',
        url: `/api/v1/activities/${id}/points?limit=4&afterSeq=${page1.nextAfterSeq}`,
        headers: rider.headers,
      })
    ).json();
    expect(page2.items.map((x: { seq: number }) => x.seq)).toEqual([4, 5, 6, 7]);
    const last = (
      await inject({
        method: 'GET',
        url: `/api/v1/activities/${id}/points?afterSeq=7`,
        headers: rider.headers,
      })
    ).json();
    expect(last).toMatchObject({ nextAfterSeq: null });
    expect(last.items).toHaveLength(2);

    for (const q of ['limit=0', 'limit=5001', 'afterSeq=-2', 'afterSeq=abc']) {
      const res = await inject({
        method: 'GET',
        url: `/api/v1/activities/${id}/points?${q}`,
        headers: rider.headers,
      });
      expect(res.statusCode, q).toBe(400);
    }
    const big = await inject({
      method: 'GET',
      url: `/api/v1/activities/${id}/points?limit=5000`,
      headers: rider.headers,
    });
    expect(big.statusCode).toBe(200);
  });

  it('patches stats partially', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const res = await inject({
      method: 'PATCH',
      url: `/api/v1/activities/${id}`,
      headers: rider.headers,
      payload: { distanceKm: 8.8, steps: null },
    });
    expect(res.statusCode, res.body).toBe(200);
    expect(res.json()).toMatchObject({
      id,
      distanceKm: 8.8,
      steps: null,
      durationSec: 1800,
      calories: 320.5,
    });

    const empty = await inject({
      method: 'PATCH',
      url: `/api/v1/activities/${id}`,
      headers: rider.headers,
      payload: {},
    });
    expect(empty.statusCode).toBe(400);
    const negative = await inject({
      method: 'PATCH',
      url: `/api/v1/activities/${id}`,
      headers: rider.headers,
      payload: { calories: -3 },
    });
    expect(negative.statusCode).toBe(400);
    const backwards = await inject({
      method: 'PATCH',
      url: `/api/v1/activities/${id}`,
      headers: rider.headers,
      payload: { endTime: '2026-11-01T05:59:59.000Z' },
    });
    expect(backwards.statusCode).toBe(422);
    const ended = await inject({
      method: 'PATCH',
      url: `/api/v1/activities/${id}`,
      headers: rider.headers,
      payload: { endTime: null },
    });
    expect(ended.json().endTime).toBeNull();
  });

  it('keeps activities private: other riders get 404 on every route', async () => {
    const owner = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const { id } = await save(owner);
    await uploadPoints(owner, id, { points: points(0, 3) });

    const attempts: InjectOptions[] = [
      { method: 'GET', url: `/api/v1/activities/${id}` },
      { method: 'PATCH', url: `/api/v1/activities/${id}`, payload: { distanceKm: 1 } },
      { method: 'DELETE', url: `/api/v1/activities/${id}` },
      { method: 'POST', url: `/api/v1/activities/${id}/points`, payload: { points: points(10, 1) } },
      { method: 'GET', url: `/api/v1/activities/${id}/points` },
      { method: 'GET', url: `/api/v1/activities/${randomUUID()}` },
    ];
    for (const attempt of attempts) {
      const res = await inject({ ...attempt, headers: other.headers });
      expect(res.statusCode, `${attempt.method} ${attempt.url}`).toBe(404);
      expect(res.json().error.code).toBe('ACTIVITY_NOT_FOUND');
    }
    const list = (await inject({ method: 'GET', url: '/api/v1/activities', headers: other.headers })).json();
    expect(list).toEqual({ items: [], nextCursor: null });

    // Nothing the stranger tried changed anything.
    const stored = await ctx.prisma.activity.findUniqueOrThrow({ where: { id } });
    expect(stored).toMatchObject({ distanceKm: 5.2, pointCount: 3 });
    expect(await ctx.prisma.activityPoint.count({ where: { activityId: id } })).toBe(3);
  });

  it('lists my activities newest first with cursor pagination and a type filter', async () => {
    const rider = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const times = ['2026-11-01', '2026-11-02', '2026-11-03', '2026-11-04', '2026-11-05'];
    const ids: string[] = [];
    for (const [i, day] of times.entries()) {
      const a = await save(rider, {
        type: i % 2 === 0 ? 'running' : 'cycling',
        startTime: `${day}T06:00:00.000Z`,
        endTime: null,
      });
      ids.push(a.id);
    }
    // Two with the very same start time are ordered by id and never skipped.
    const tieA = await save(rider, { startTime: '2026-11-03T06:00:00.000Z', endTime: null });
    const tieB = await save(rider, { startTime: '2026-11-03T06:00:00.000Z', endTime: null });
    await save(other, { startTime: '2026-11-09T06:00:00.000Z', endTime: null });

    const seen: string[] = [];
    let cursor: string | null = null;
    let pages = 0;
    do {
      const url: string = `/api/v1/activities?limit=3${cursor ? `&cursor=${encodeURIComponent(cursor)}` : ''}`;
      const res = await inject({ method: 'GET', url, headers: rider.headers });
      expect(res.statusCode, res.body).toBe(200);
      const page: { items: Array<{ id: string; startTime: string }>; nextCursor: string | null } = res.json();
      expect(page.items.length).toBeLessThanOrEqual(3);
      seen.push(...page.items.map((x) => x.id));
      cursor = page.nextCursor;
      pages += 1;
    } while (cursor);
    expect(pages).toBe(3);
    expect(seen).toHaveLength(7);
    expect(new Set(seen).size).toBe(7);
    expect(seen[0]).toBe(ids[4]);
    expect(seen[6]).toBe(ids[0]);
    expect(new Set(seen.slice(2, 5))).toEqual(new Set([ids[2], tieA.id, tieB.id]));

    const running = (
      await inject({ method: 'GET', url: '/api/v1/activities?type=cycling', headers: rider.headers })
    ).json();
    expect(running.items.map((x: { type: string }) => x.type)).toEqual(['cycling', 'cycling']);

    const bad = await inject({
      method: 'GET',
      url: '/api/v1/activities?cursor=not-a-cursor',
      headers: rider.headers,
    });
    expect(bad.statusCode).toBe(400);
    expect(bad.json().error.code).toBe('INVALID_CURSOR');
    const badType = await inject({
      method: 'GET',
      url: '/api/v1/activities?type=swimming',
      headers: rider.headers,
    });
    expect(badType.statusCode).toBe(400);
  });

  it('deletes an activity and cascades its points', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const keep = await save(rider);
    await uploadPoints(rider, id, { points: points(0, 10) });
    await uploadPoints(rider, keep.id, { points: points(0, 2) });

    const res = await inject({ method: 'DELETE', url: `/api/v1/activities/${id}`, headers: rider.headers });
    expect(res.statusCode).toBe(204);
    expect(res.body).toBe('');
    expect(await ctx.prisma.activityPoint.count({ where: { activityId: id } })).toBe(0);
    expect(await ctx.prisma.activityPoint.count({ where: { activityId: keep.id } })).toBe(2);
    const gone = await inject({ method: 'GET', url: `/api/v1/activities/${id}`, headers: rider.headers });
    expect(gone.statusCode).toBe(404);
    const again = await inject({ method: 'DELETE', url: `/api/v1/activities/${id}`, headers: rider.headers });
    expect(again.statusCode).toBe(404);
  });

  it('removes activities and points when the account is deleted', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    await uploadPoints(rider, id, { points: points(0, 3) });
    await ctx.prisma.user.delete({ where: { id: rider.id } });
    expect(await ctx.prisma.activity.count()).toBe(0);
    expect(await ctx.prisma.activityPoint.count()).toBe(0);
  });
});
