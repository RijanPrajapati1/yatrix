import { randomUUID } from 'node:crypto';
import type { InjectOptions } from 'fastify';
import { describe, expect, it } from 'vitest';
import { useTestApp } from './helpers/context.js';
import { registerUser, type TestUser } from './helpers/factories.js';

const ctx = useTestApp();
const inject = (options: InjectOptions) => ctx.app.inject(options);

function journeyBody(overrides: Record<string, unknown> = {}) {
  return {
    id: randomUUID(),
    title: 'Kathmandu to Pokhara',
    description: 'Four days on the Prithvi highway.',
    startDate: '2026-11-01T06:00:00.000Z',
    endDate: '2026-11-04T18:00:00.000Z',
    visibility: 'private',
    distanceKm: 210.5,
    coverUrl: 'https://cdn.example.com/cover.jpg',
    ...overrides,
  };
}

type JourneyJson = ReturnType<typeof journeyBody> & { pointCount: number; stopCount: number };

async function save(user: TestUser, overrides: Record<string, unknown> = {}) {
  const body = journeyBody(overrides);
  const res = await inject({ method: 'POST', url: '/api/v1/journeys', headers: user.headers, payload: body });
  expect(res.statusCode, res.body).toBe(201);
  return res.json() as JourneyJson;
}

function stopBody(overrides: Record<string, unknown> = {}) {
  return {
    id: randomUUID(),
    kind: 'note',
    title: 'Lunch break',
    text: 'Dal bhat by the river.',
    recordedAt: '2026-11-01T12:00:00.000Z',
    ...overrides,
  };
}

const postStop = (user: TestUser, journeyId: string, body: unknown) =>
  inject({
    method: 'POST',
    url: `/api/v1/journeys/${journeyId}/stops`,
    headers: user.headers,
    payload: body as object,
  });

function points(from: number, count: number) {
  return Array.from({ length: count }, (_, i) => ({
    seq: from + i,
    lat: 27.7 + (from + i) * 0.0001,
    lng: 85.3,
    alt: 1300,
    acc: 5,
    t: Date.UTC(2026, 10, 1, 6, 0, 0) + (from + i) * 1000,
  }));
}

const uploadPoints = (user: TestUser, id: string, body: unknown) =>
  inject({
    method: 'POST',
    url: `/api/v1/journeys/${id}/points`,
    headers: user.headers,
    payload: body as object,
  });

const follow = (follower: TestUser, target: TestUser) =>
  inject({ method: 'PUT', url: `/api/v1/users/${target.id}/follow`, headers: follower.headers });

describe('journeys', () => {
  it('requires authentication on every route', async () => {
    const id = randomUUID();
    const stopId = randomUUID();
    for (const [method, url] of [
      ['POST', '/api/v1/journeys'],
      ['GET', '/api/v1/journeys'],
      ['GET', `/api/v1/journeys/${id}`],
      ['PATCH', `/api/v1/journeys/${id}`],
      ['DELETE', `/api/v1/journeys/${id}`],
      ['POST', `/api/v1/journeys/${id}/points`],
      ['GET', `/api/v1/journeys/${id}/points`],
      ['POST', `/api/v1/journeys/${id}/stops`],
      ['PATCH', `/api/v1/journeys/${id}/stops/${stopId}`],
      ['DELETE', `/api/v1/journeys/${id}/stops/${stopId}`],
    ] as const) {
      const res = await inject({
        method,
        url,
        payload: method === 'GET' || method === 'DELETE' ? undefined : {},
      });
      expect(res.statusCode, `${method} ${url}`).toBe(401);
    }
  });

  it('creates a journey once (201) and updates it on a repeat upload (200)', async () => {
    const rider = await registerUser(ctx.app);
    const body = journeyBody({ visibility: 'followers' });
    const first = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: body,
    });
    expect(first.statusCode, first.body).toBe(201);
    expect(first.json()).toEqual({
      ...body,
      startDate: body.startDate,
      pointCount: 0,
      stopCount: 0,
      createdAt: expect.any(String),
      updatedAt: expect.any(String),
    });

    const again = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: { ...body, title: 'Renamed', distanceKm: 300, endDate: '2026-11-05T18:00:00.000Z' },
    });
    expect(again.statusCode, again.body).toBe(200);
    expect(again.json()).toMatchObject({
      id: body.id,
      title: 'Renamed',
      distanceKm: 300,
      endDate: '2026-11-05T18:00:00.000Z',
      visibility: 'followers',
    });
    expect(again.json().createdAt).toBe(first.json().createdAt);

    const identical = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: body,
    });
    expect(identical.statusCode).toBe(200);
    expect(await ctx.prisma.journey.count()).toBe(1);
  });

  it('applies defaults on create and keeps omitted fields on a repeat upload', async () => {
    const rider = await registerUser(ctx.app);
    const id = randomUUID();
    const minimal = { id, title: '  Day trip ', startDate: '2026-11-01T06:00:00.000Z' };
    const first = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: minimal,
    });
    expect(first.statusCode, first.body).toBe(201);
    expect(first.json()).toMatchObject({
      title: 'Day trip',
      description: '',
      endDate: null,
      visibility: 'private',
      distanceKm: 0,
      coverUrl: null,
    });
    await inject({
      method: 'PATCH',
      url: `/api/v1/journeys/${id}`,
      headers: rider.headers,
      payload: { visibility: 'public', distanceKm: 12 },
    });
    const again = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: minimal,
    });
    expect(again.statusCode).toBe(200);
    expect(again.json()).toMatchObject({ visibility: 'public', distanceKm: 12 });
  });

  it('keeps null and 0 apart and never lets the body choose the owner or counters', async () => {
    const rider = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    // Unknown properties are dropped, so the body cannot pick the owner or the counters.
    const clean = await save(rider, {
      distanceKm: 0,
      endDate: null,
      coverUrl: null,
      userId: other.id,
      pointCount: 99,
    });
    expect(clean).toMatchObject({
      distanceKm: 0,
      endDate: null,
      coverUrl: null,
      pointCount: 0,
      stopCount: 0,
    });
    expect(await ctx.prisma.journey.count({ where: { id: clean.id, userId: rider.id } })).toBe(1);

    // null clears endDate and coverUrl on an existing journey.
    const full = await save(rider);
    expect(full.endDate).not.toBeNull();
    const cleared = await inject({
      method: 'PATCH',
      url: `/api/v1/journeys/${full.id}`,
      headers: rider.headers,
      payload: { endDate: null, coverUrl: null },
    });
    expect(cleared.json()).toMatchObject({ endDate: null, coverUrl: null });
    const stored = await ctx.prisma.journey.findUniqueOrThrow({ where: { id: full.id } });
    expect(stored.endDate).toBeNull();
    expect(stored.coverUrl).toBeNull();
  });

  it('handles simultaneous uploads of the same id without duplicates or errors', async () => {
    const rider = await registerUser(ctx.app);
    const body = journeyBody();
    const results = await Promise.all(
      Array.from({ length: 6 }, () =>
        inject({ method: 'POST', url: '/api/v1/journeys', headers: rider.headers, payload: body }),
      ),
    );
    expect(results.map((r) => r.statusCode).sort()).toEqual([200, 200, 200, 200, 200, 201]);
    expect(await ctx.prisma.journey.count()).toBe(1);
  });

  it('rejects an id that belongs to another rider without exposing it', async () => {
    const owner = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const mine = await save(owner, { title: 'Mine', visibility: 'public' });
    const res = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: other.headers,
      payload: journeyBody({ id: mine.id, title: 'Hijacked' }),
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('JOURNEY_ID_TAKEN');
    expect(res.body).not.toContain(owner.id);
    const stored = await ctx.prisma.journey.findUniqueOrThrow({ where: { id: mine.id } });
    expect(stored).toMatchObject({ userId: owner.id, title: 'Mine' });
  });

  it('validates the journey body', async () => {
    const rider = await registerUser(ctx.app);
    const bad: Array<[string, Record<string, unknown>]> = [
      ['empty title', { title: '' }],
      ['blank title', { title: '   ' }],
      ['title over 120', { title: 'x'.repeat(121) }],
      ['description over 2000', { description: 'x'.repeat(2001) }],
      ['negative distance', { distanceKm: -1 }],
      ['distance over the cap', { distanceKm: 100_001 }],
      ['unknown visibility', { visibility: 'friends' }],
      ['id not a uuid', { id: 'abc' }],
      ['bad startDate', { startDate: 'yesterday' }],
      ['bad endDate', { endDate: 'tomorrow' }],
      ['cover over 2048', { coverUrl: `https://example.com/${'a'.repeat(2048)}` }],
    ];
    for (const [name, overrides] of bad) {
      const res = await inject({
        method: 'POST',
        url: '/api/v1/journeys',
        headers: rider.headers,
        payload: journeyBody(overrides),
      });
      expect(res.statusCode, name).toBe(400);
      expect(res.json().error.code, name).toBe('VALIDATION_ERROR');
    }
    const notUrl = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: journeyBody({ coverUrl: 'javascript:alert(1)' }),
    });
    expect(notUrl.statusCode).toBe(400);
    const { id: _omit, ...noId } = journeyBody();
    const missing = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: noId,
    });
    expect(missing.statusCode).toBe(400);

    const backwards = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: journeyBody({ endDate: '2026-10-31T00:00:00.000Z' }),
    });
    expect(backwards.statusCode).toBe(422);
    expect(backwards.json().error.code).toBe('JOURNEY_END_BEFORE_START');
    expect(await ctx.prisma.journey.count()).toBe(0);
  });

  it('patches a journey partially and checks the dates together', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const url = `/api/v1/journeys/${id}`;
    const res = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { title: 'New title', visibility: 'public' },
    });
    expect(res.statusCode, res.body).toBe(200);
    expect(res.json()).toMatchObject({ title: 'New title', visibility: 'public', distanceKm: 210.5 });

    const empty = await inject({ method: 'PATCH', url, headers: rider.headers, payload: {} });
    expect(empty.statusCode).toBe(400);
    const negative = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { distanceKm: -3 },
    });
    expect(negative.statusCode).toBe(400);
    // The new start date is after the stored end date.
    const startLate = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { startDate: '2026-12-01T00:00:00.000Z' },
    });
    expect(startLate.statusCode).toBe(422);
    const endEarly = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { endDate: '2026-11-01T05:59:59.000Z' },
    });
    expect(endEarly.statusCode).toBe(422);
    expect(endEarly.json().error.code).toBe('JOURNEY_END_BEFORE_START');
    const stillOpen = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { startDate: '2026-11-02T00:00:00.000Z', endDate: '2026-11-03T00:00:00.000Z' },
    });
    expect(stillOpen.statusCode).toBe(200);
  });

  it('uploads points idempotently and keeps pointCount in step', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);

    const first = await uploadPoints(rider, id, { points: points(0, 5) });
    expect(first.statusCode, first.body).toBe(200);
    expect(first.json()).toEqual({ accepted: 5, total: 5 });
    expect((await uploadPoints(rider, id, { points: points(0, 5) })).json()).toEqual({
      accepted: 0,
      total: 5,
    });
    expect((await uploadPoints(rider, id, { points: points(3, 4) })).json()).toEqual({
      accepted: 2,
      total: 7,
    });
    const dup = await uploadPoints(rider, id, { points: [...points(7, 1), ...points(7, 1)] });
    expect(dup.json()).toEqual({ accepted: 1, total: 8 });

    expect(await ctx.prisma.journeyPoint.count({ where: { journeyId: id } })).toBe(8);
    const detail = await inject({ method: 'GET', url: `/api/v1/journeys/${id}`, headers: rider.headers });
    expect(detail.json().pointCount).toBe(8);

    // Re-sending the journey does not reset the counters.
    const resync = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: journeyBody({ id, distanceKm: 250 }),
    });
    expect(resync.json()).toMatchObject({ distanceKm: 250, pointCount: 8 });

    // Optional fields default to 0.
    await uploadPoints(rider, id, { points: [{ seq: 5000, lat: 1, lng: 2, t: 1_700_000_000_000 }] });
    const stored = await ctx.prisma.journeyPoint.findUniqueOrThrow({
      where: { journeyId_seq: { journeyId: id, seq: 5000 } },
    });
    expect(stored).toMatchObject({ altitude: 0, accuracy: 0 });
  });

  it('survives parallel point uploads with a correct total', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    await Promise.all(
      [0, 50, 100, 25, 0].map((from) => uploadPoints(rider, id, { points: points(from, 50) })),
    );
    const detail = await inject({ method: 'GET', url: `/api/v1/journeys/${id}`, headers: rider.headers });
    expect(detail.json().pointCount).toBe(150);
  });

  it('validates points and enforces the per-journey cap', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const p = points(0, 1)[0]!;
    const cases: Array<[string, unknown]> = [
      ['empty batch', { points: [] }],
      ['more than 1000 points', { points: points(0, 1001) }],
      ['lat above 90', { points: [{ ...p, lat: 90.5 }] }],
      ['lng below -180', { points: [{ ...p, lng: -181 }] }],
      ['negative seq', { points: [{ ...p, seq: -1 }] }],
      ['fractional seq', { points: [{ ...p, seq: 1.5 }] }],
      ['time as a string', { points: [{ ...p, t: '2026-11-01T06:00:00Z' }] }],
      ['missing time', { points: [{ seq: 0, lat: 1, lng: 1 }] }],
      ['no points key', {}],
    ];
    for (const [name, body] of cases) {
      expect((await uploadPoints(rider, id, body)).statusCode, name).toBe(400);
    }
    const max = await uploadPoints(rider, id, { points: points(0, 1000) });
    expect(max.json()).toEqual({ accepted: 1000, total: 1000 });

    // Past the cap the whole request is refused and nothing is kept.
    await ctx.prisma.journey.update({ where: { id }, data: { pointCount: 0 } });
    await ctx.prisma.$executeRaw`
      INSERT INTO journey_points (journey_id, seq, lat, lng, recorded_at)
      SELECT ${id}::uuid, g, 1, 1, now() FROM generate_series(1000, 499999) AS g`;
    const full = await uploadPoints(rider, id, { points: points(500_000, 2) });
    expect(full.statusCode, full.body).toBe(422);
    expect(full.json().error.code).toBe('TOO_MANY_POINTS');
    expect(await ctx.prisma.journeyPoint.count({ where: { journeyId: id } })).toBe(500_000 - 1000 + 1000);
  }, 60_000);

  it('pages points by seq in the {seq,lat,lng,alt,acc,t} shape', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    await uploadPoints(rider, id, { points: points(5, 5) });
    await uploadPoints(rider, id, { points: points(0, 5) });
    const get = (query: string) =>
      inject({ method: 'GET', url: `/api/v1/journeys/${id}/points${query}`, headers: rider.headers });

    const all = await get('');
    expect(all.json().items.map((x: { seq: number }) => x.seq)).toEqual([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
    expect(all.json().nextAfterSeq).toBeNull();
    expect(all.json().items[0]).toEqual(points(0, 1)[0]);

    const page1 = (await get('?limit=4')).json();
    expect(page1.items.map((x: { seq: number }) => x.seq)).toEqual([0, 1, 2, 3]);
    expect(page1.nextAfterSeq).toBe(3);
    const page2 = (await get(`?limit=4&afterSeq=${page1.nextAfterSeq}`)).json();
    expect(page2.items.map((x: { seq: number }) => x.seq)).toEqual([4, 5, 6, 7]);
    const last = (await get('?afterSeq=7')).json();
    expect(last.nextAfterSeq).toBeNull();
    expect(last.items).toHaveLength(2);
    for (const q of ['limit=0', 'limit=5001', 'afterSeq=-2', 'afterSeq=abc']) {
      expect((await get(`?${q}`)).statusCode, q).toBe(400);
    }
  });

  it('creates stops idempotently (201 then 200) and keeps stopCount in step', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const body = stopBody();
    const first = await postStop(rider, id, body);
    expect(first.statusCode, first.body).toBe(201);
    expect(first.json()).toEqual({
      id: body.id,
      journeyId: id,
      kind: 'note',
      title: 'Lunch break',
      text: 'Dal bhat by the river.',
      photoUrl: null,
      placeName: null,
      lat: null,
      lng: null,
      recordedAt: '2026-11-01T12:00:00.000Z',
      createdAt: expect.any(String),
      updatedAt: expect.any(String),
    });
    const again = await postStop(rider, id, { ...body, text: 'Edited.' });
    expect(again.statusCode, again.body).toBe(200);
    expect(again.json()).toMatchObject({ text: 'Edited.', title: 'Lunch break' });
    expect(again.json().createdAt).toBe(first.json().createdAt);
    expect((await postStop(rider, id, body)).statusCode).toBe(200);
    expect(await ctx.prisma.journeyStop.count()).toBe(1);

    const detail = (
      await inject({ method: 'GET', url: `/api/v1/journeys/${id}`, headers: rider.headers })
    ).json();
    expect(detail.stopCount).toBe(1);
    expect(detail.stops).toHaveLength(1);

    // Re-sending the journey does not reset stopCount.
    const resync = await inject({
      method: 'POST',
      url: '/api/v1/journeys',
      headers: rider.headers,
      payload: journeyBody({ id }),
    });
    expect(resync.json().stopCount).toBe(1);

    const results = await Promise.all(
      Array.from({ length: 5 }, () => postStop(rider, id, stopBody({ id: body.id }))),
    );
    expect(results.map((r) => r.statusCode)).toEqual([200, 200, 200, 200, 200]);
    const parallel = await Promise.all(Array.from({ length: 6 }, () => postStop(rider, id, stopBody())));
    expect(parallel.every((r) => r.statusCode === 201)).toBe(true);
    const total = (
      await inject({ method: 'GET', url: `/api/v1/journeys/${id}`, headers: rider.headers })
    ).json();
    expect(total.stopCount).toBe(7);
    expect(await ctx.prisma.journeyStop.count({ where: { journeyId: id } })).toBe(7);
  });

  it('stores photo and place stops and keeps nullable fields null', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const photo = await postStop(rider, id, {
      id: randomUUID(),
      kind: 'photo',
      photoUrl: 'https://api.example.com/uploads/2026/11/abc.jpg',
      title: null,
      text: null,
      lat: 27.7,
      lng: 85.3,
      recordedAt: '2026-11-01T13:00:00.000Z',
    });
    expect(photo.statusCode, photo.body).toBe(201);
    expect(photo.json()).toMatchObject({
      kind: 'photo',
      photoUrl: 'https://api.example.com/uploads/2026/11/abc.jpg',
      title: null,
      text: null,
      placeName: null,
      lat: 27.7,
      lng: 85.3,
    });
    const place = await postStop(rider, id, {
      id: randomUUID(),
      kind: 'place',
      placeName: 'Bandipur',
      lat: 0,
      lng: 0,
      recordedAt: '2026-11-01T14:00:00.000Z',
    });
    expect(place.statusCode, place.body).toBe(201);
    expect(place.json()).toMatchObject({
      lat: 0,
      lng: 0,
      placeName: 'Bandipur',
      title: null,
      text: null,
      photoUrl: null,
    });
    // Blank strings become null.
    const blank = await postStop(rider, id, stopBody({ title: '   ', placeName: '' }));
    expect(blank.json()).toMatchObject({ title: null, placeName: null });
  });

  it('validates stops', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const photo = {
      kind: 'photo',
      photoUrl: 'https://cdn.example.com/a.jpg',
      text: undefined,
      title: undefined,
    };
    const bad: Array<[string, Record<string, unknown>]> = [
      ['photo without photoUrl', { kind: 'photo', text: undefined, title: undefined }],
      ['photo with null photoUrl', { kind: 'photo', photoUrl: null }],
      ['photo with blank photoUrl', { kind: 'photo', photoUrl: '  ' }],
      ['note without text', { kind: 'note', text: undefined }],
      ['note with blank text', { kind: 'note', text: '   ' }],
      ['place without coordinates', { kind: 'place', text: undefined }],
      ['place with only lat', { kind: 'place', lat: 1 }],
      ['lat without lng', { lat: 10 }],
      ['lng without lat', { lng: 10 }],
      ['lat above 90', { ...photo, lat: 91, lng: 0 }],
      ['lat below -90', { ...photo, lat: -90.1, lng: 0 }],
      ['lng above 180', { ...photo, lat: 0, lng: 180.1 }],
      ['lng below -180', { ...photo, lat: 0, lng: -181 }],
      ['photoUrl not http(s)', { ...photo, photoUrl: 'ftp://x/y.jpg' }],
      ['photoUrl over 2048', { ...photo, photoUrl: `https://x.com/${'a'.repeat(2048)}` }],
      ['unknown kind', { kind: 'video' }],
      ['title over 120', { title: 'x'.repeat(121) }],
      ['text over 4000', { text: 'x'.repeat(4001) }],
      ['placeName over 200', { placeName: 'x'.repeat(201) }],
      ['bad recordedAt', { recordedAt: 'noon' }],
      ['id not a uuid', { id: 'nope' }],
    ];
    for (const [name, overrides] of bad) {
      const res = await postStop(rider, id, stopBody(overrides));
      expect(res.statusCode, name).toBe(400);
      expect(res.json().error.code, name).toBe('VALIDATION_ERROR');
    }
    const { recordedAt: _omit, ...noTime } = stopBody();
    expect((await postStop(rider, id, noTime)).statusCode).toBe(400);
    expect(await ctx.prisma.journeyStop.count()).toBe(0);
    const ok = await postStop(rider, id, stopBody({ ...photo, lat: -90, lng: 180 }));
    expect(ok.statusCode, ok.body).toBe(201);
  });

  it('rejects a stop id that belongs to another journey', async () => {
    const owner = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const a = await save(owner);
    const b = await save(owner);
    const theirs = await save(other);
    const stop = stopBody();
    expect((await postStop(owner, a.id, stop)).statusCode).toBe(201);

    for (const [user, journeyId] of [
      [owner, b.id],
      [other, theirs.id],
    ] as const) {
      const res = await postStop(user, journeyId, { ...stop, text: 'Hijacked' });
      expect(res.statusCode, res.body).toBe(409);
      expect(res.json().error.code).toBe('STOP_ID_TAKEN');
      expect(res.body).not.toContain(a.id);
    }
    const stored = await ctx.prisma.journeyStop.findUniqueOrThrow({ where: { id: stop.id } });
    expect(stored).toMatchObject({ journeyId: a.id, text: 'Dal bhat by the river.' });
    expect(await ctx.prisma.journeyStop.count()).toBe(1);
    expect((await ctx.prisma.journey.findUniqueOrThrow({ where: { id: b.id } })).stopCount).toBe(0);
  });

  it('caps stops per journey', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    await ctx.prisma.$executeRaw`
      INSERT INTO journey_stops (id, journey_id, kind, text, recorded_at, updated_at)
      SELECT gen_random_uuid(), ${id}::uuid, 'note', 'x', now(), now() FROM generate_series(1, 2000)`;
    await ctx.prisma.journey.update({ where: { id }, data: { stopCount: 2000 } });
    const res = await postStop(rider, id, stopBody());
    expect(res.statusCode, res.body).toBe(422);
    expect(res.json().error.code).toBe('TOO_MANY_STOPS');
    expect(await ctx.prisma.journeyStop.count()).toBe(2000);
  });

  it('patches and deletes stops', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const stop = stopBody();
    await postStop(rider, id, stop);
    const url = `/api/v1/journeys/${id}/stops/${stop.id}`;

    const patched = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { title: null, placeName: 'Trishuli', lat: 27.9, lng: 85.1 },
    });
    expect(patched.statusCode, patched.body).toBe(200);
    expect(patched.json()).toMatchObject({
      title: null,
      text: 'Dal bhat by the river.',
      placeName: 'Trishuli',
      lat: 27.9,
      lng: 85.1,
    });
    const bad: Array<[string, Record<string, unknown>, number]> = [
      ['empty patch', {}, 400],
      ['lat alone cleared', { lat: null }, 400],
      ['note loses its text', { text: null }, 400],
      ['becomes a photo without a url', { kind: 'photo' }, 400],
      ['bad lng', { lng: 200 }, 400],
    ];
    for (const [name, payload, status] of bad) {
      expect((await inject({ method: 'PATCH', url, headers: rider.headers, payload })).statusCode, name).toBe(
        status,
      );
    }
    const toPhoto = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { kind: 'photo', photoUrl: 'https://cdn.example.com/p.jpg' },
    });
    expect(toPhoto.json()).toMatchObject({ kind: 'photo', photoUrl: 'https://cdn.example.com/p.jpg' });
    const clearedCoords = await inject({
      method: 'PATCH',
      url,
      headers: rider.headers,
      payload: { lat: null, lng: null },
    });
    expect(clearedCoords.json()).toMatchObject({ lat: null, lng: null });
    const missing = await inject({
      method: 'PATCH',
      url: `/api/v1/journeys/${id}/stops/${randomUUID()}`,
      headers: rider.headers,
      payload: { title: 'x' },
    });
    expect(missing.statusCode).toBe(404);
    expect(missing.json().error.code).toBe('STOP_NOT_FOUND');

    const del = await inject({ method: 'DELETE', url, headers: rider.headers });
    expect(del.statusCode).toBe(204);
    expect(del.body).toBe('');
    expect((await ctx.prisma.journey.findUniqueOrThrow({ where: { id } })).stopCount).toBe(0);
    const again = await inject({ method: 'DELETE', url, headers: rider.headers });
    expect(again.statusCode).toBe(404);
    expect(again.json().error.code).toBe('STOP_NOT_FOUND');
  });

  it('keeps journeys private to their owner for writes: other riders get 404 on every route', async () => {
    const owner = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const { id } = await save(owner);
    await uploadPoints(owner, id, { points: points(0, 3) });
    const stop = stopBody();
    await postStop(owner, id, stop);

    const attempts: InjectOptions[] = [
      { method: 'GET', url: `/api/v1/journeys/${id}` },
      { method: 'PATCH', url: `/api/v1/journeys/${id}`, payload: { title: 'x' } },
      { method: 'DELETE', url: `/api/v1/journeys/${id}` },
      { method: 'POST', url: `/api/v1/journeys/${id}/points`, payload: { points: points(10, 1) } },
      { method: 'GET', url: `/api/v1/journeys/${id}/points` },
      { method: 'POST', url: `/api/v1/journeys/${id}/stops`, payload: stopBody() },
      { method: 'PATCH', url: `/api/v1/journeys/${id}/stops/${stop.id}`, payload: { text: 'x' } },
      { method: 'DELETE', url: `/api/v1/journeys/${id}/stops/${stop.id}` },
      { method: 'GET', url: `/api/v1/journeys/${randomUUID()}` },
    ];
    for (const attempt of attempts) {
      const res = await inject({ ...attempt, headers: other.headers });
      expect(res.statusCode, `${attempt.method} ${attempt.url}`).toBe(404);
      expect(res.json().error.code).toBe('JOURNEY_NOT_FOUND');
    }
    const list = (await inject({ method: 'GET', url: '/api/v1/journeys', headers: other.headers })).json();
    expect(list).toEqual({ items: [], nextCursor: null });

    const stored = await ctx.prisma.journey.findUniqueOrThrow({ where: { id } });
    expect(stored).toMatchObject({ title: 'Kathmandu to Pokhara', pointCount: 3, stopCount: 1 });
    expect(await ctx.prisma.journeyPoint.count({ where: { journeyId: id } })).toBe(3);
    expect(await ctx.prisma.journeyStop.count({ where: { journeyId: id } })).toBe(1);
  });

  it('applies the visibility matrix to the journey, its stops and its points', async () => {
    const owner = await registerUser(ctx.app);
    const follower = await registerUser(ctx.app);
    const stranger = await registerUser(ctx.app);
    expect((await follow(follower, owner)).statusCode).toBe(200);
    // Following in the other direction gives the owner no access to the stranger's data and vice versa.
    const ids: Record<string, string> = {};
    for (const visibility of ['private', 'followers', 'public']) {
      const j = await save(owner, { visibility });
      ids[visibility] = j.id;
      await uploadPoints(owner, j.id, { points: points(0, 3) });
      await postStop(owner, j.id, stopBody());
    }

    const expected: Record<string, Record<string, boolean>> = {
      owner: { private: true, followers: true, public: true },
      follower: { private: false, followers: true, public: true },
      stranger: { private: false, followers: false, public: true },
    };
    const viewers = { owner, follower, stranger };
    for (const [who, user] of Object.entries(viewers)) {
      for (const visibility of ['private', 'followers', 'public']) {
        const allowed = expected[who]![visibility]!;
        const label = `${who} -> ${visibility}`;
        const detail = await inject({
          method: 'GET',
          url: `/api/v1/journeys/${ids[visibility]}`,
          headers: user.headers,
        });
        const pts = await inject({
          method: 'GET',
          url: `/api/v1/journeys/${ids[visibility]}/points`,
          headers: user.headers,
        });
        if (allowed) {
          expect(detail.statusCode, label).toBe(200);
          expect(detail.json().stops, label).toHaveLength(1);
          expect(detail.json().visibility).toBe(visibility);
          expect(pts.statusCode, label).toBe(200);
          expect(pts.json().items, label).toHaveLength(3);
        } else {
          expect(detail.statusCode, label).toBe(404);
          expect(detail.json().error.code, label).toBe('JOURNEY_NOT_FOUND');
          expect(pts.statusCode, label).toBe(404);
        }
      }
    }

    // Visible does not mean writable, and the lists stay private to the owner.
    const write = await inject({
      method: 'PATCH',
      url: `/api/v1/journeys/${ids.public}`,
      headers: follower.headers,
      payload: { title: 'Mine now' },
    });
    expect(write.statusCode).toBe(404);
    const del = await inject({
      method: 'DELETE',
      url: `/api/v1/journeys/${ids.public}`,
      headers: stranger.headers,
    });
    expect(del.statusCode).toBe(404);
    const list = (await inject({ method: 'GET', url: '/api/v1/journeys', headers: follower.headers })).json();
    expect(list.items).toEqual([]);

    // What a reader sees is exactly the journey, its stops and its points: no owner data.
    const seen = (
      await inject({ method: 'GET', url: `/api/v1/journeys/${ids.public}`, headers: stranger.headers })
    ).json();
    expect(Object.keys(seen).sort()).toEqual(
      [
        'id',
        'title',
        'description',
        'startDate',
        'endDate',
        'visibility',
        'distanceKm',
        'pointCount',
        'stopCount',
        'coverUrl',
        'createdAt',
        'updatedAt',
        'stops',
      ].sort(),
    );
    expect(JSON.stringify(seen)).not.toContain(owner.id);
    expect(JSON.stringify(seen)).not.toContain(owner.email);

    // Unfollowing closes the followers-only door again; changing visibility takes effect at once.
    await inject({ method: 'DELETE', url: `/api/v1/users/${owner.id}/follow`, headers: follower.headers });
    const closed = await inject({
      method: 'GET',
      url: `/api/v1/journeys/${ids.followers}`,
      headers: follower.headers,
    });
    expect(closed.statusCode).toBe(404);
    await inject({
      method: 'PATCH',
      url: `/api/v1/journeys/${ids.public}`,
      headers: owner.headers,
      payload: { visibility: 'private' },
    });
    const hidden = await inject({
      method: 'GET',
      url: `/api/v1/journeys/${ids.public}`,
      headers: stranger.headers,
    });
    expect(hidden.statusCode).toBe(404);
  });

  it('hides journeys of a disabled account from other riders', async () => {
    const owner = await registerUser(ctx.app);
    const stranger = await registerUser(ctx.app);
    const j = await save(owner, { visibility: 'public' });
    await ctx.prisma.user.update({ where: { id: owner.id }, data: { disabledAt: new Date() } });
    const res = await inject({ method: 'GET', url: `/api/v1/journeys/${j.id}`, headers: stranger.headers });
    expect(res.statusCode).toBe(404);
  });

  it('returns stops ordered by recordedAt then id', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const tie = '2026-11-02T08:00:00.000Z';
    const a = stopBody({ id: '00000000-0000-4000-8000-00000000000b', recordedAt: tie });
    const b = stopBody({ id: '00000000-0000-4000-8000-00000000000a', recordedAt: tie });
    const early = stopBody({ recordedAt: '2026-11-01T01:00:00.000Z' });
    const late = stopBody({ recordedAt: '2026-11-03T01:00:00.000Z' });
    for (const s of [late, a, early, b]) await postStop(rider, id, s);
    const detail = (
      await inject({ method: 'GET', url: `/api/v1/journeys/${id}`, headers: rider.headers })
    ).json();
    expect(detail.stops.map((s: { id: string }) => s.id)).toEqual([early.id, b.id, a.id, late.id]);
  });

  it('lists my journeys newest start first with cursor pagination', async () => {
    const rider = await registerUser(ctx.app);
    const other = await registerUser(ctx.app);
    const ids: string[] = [];
    for (const day of ['2026-11-01', '2026-11-02', '2026-11-03', '2026-11-04', '2026-11-05']) {
      ids.push((await save(rider, { startDate: `${day}T06:00:00.000Z`, endDate: null })).id);
    }
    const tieA = await save(rider, { startDate: '2026-11-03T06:00:00.000Z', endDate: null });
    const tieB = await save(rider, { startDate: '2026-11-03T06:00:00.000Z', endDate: null });
    await save(other, { startDate: '2026-11-09T06:00:00.000Z', endDate: null, visibility: 'public' });

    const seen: string[] = [];
    let cursor: string | null = null;
    let pages = 0;
    do {
      const url: string = `/api/v1/journeys?limit=3${cursor ? `&cursor=${encodeURIComponent(cursor)}` : ''}`;
      const res = await inject({ method: 'GET', url, headers: rider.headers });
      expect(res.statusCode, res.body).toBe(200);
      const page: { items: Array<{ id: string }>; nextCursor: string | null } = res.json();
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

    const one = (
      await inject({ method: 'GET', url: '/api/v1/journeys?limit=1', headers: rider.headers })
    ).json();
    expect(one.items).toHaveLength(1);
    expect(one.items[0]).not.toHaveProperty('stops');
    for (const q of ['cursor=not-a-cursor', 'limit=0', 'limit=101']) {
      expect(
        (await inject({ method: 'GET', url: `/api/v1/journeys?${q}`, headers: rider.headers })).statusCode,
        q,
      ).toBe(400);
    }
    const bad = await inject({
      method: 'GET',
      url: '/api/v1/journeys?cursor=not-a-cursor',
      headers: rider.headers,
    });
    expect(bad.json().error.code).toBe('INVALID_CURSOR');
  });

  it('deletes a journey and cascades its points and stops', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const keep = await save(rider);
    await uploadPoints(rider, id, { points: points(0, 10) });
    await uploadPoints(rider, keep.id, { points: points(0, 2) });
    await postStop(rider, id, stopBody());
    await postStop(rider, id, stopBody());
    await postStop(rider, keep.id, stopBody());

    const res = await inject({ method: 'DELETE', url: `/api/v1/journeys/${id}`, headers: rider.headers });
    expect(res.statusCode).toBe(204);
    expect(res.body).toBe('');
    expect(await ctx.prisma.journeyPoint.count({ where: { journeyId: id } })).toBe(0);
    expect(await ctx.prisma.journeyStop.count({ where: { journeyId: id } })).toBe(0);
    expect(await ctx.prisma.journeyPoint.count({ where: { journeyId: keep.id } })).toBe(2);
    expect(await ctx.prisma.journeyStop.count({ where: { journeyId: keep.id } })).toBe(1);
    const gone = await inject({ method: 'GET', url: `/api/v1/journeys/${id}`, headers: rider.headers });
    expect(gone.statusCode).toBe(404);
    const again = await inject({ method: 'DELETE', url: `/api/v1/journeys/${id}`, headers: rider.headers });
    expect(again.statusCode).toBe(404);
    expect(again.json().error.code).toBe('JOURNEY_NOT_FOUND');
  });

  it('removes journeys, points and stops when the account is deleted', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    await uploadPoints(rider, id, { points: points(0, 3) });
    await postStop(rider, id, stopBody());
    await ctx.prisma.user.delete({ where: { id: rider.id } });
    expect(await ctx.prisma.journey.count()).toBe(0);
    expect(await ctx.prisma.journeyPoint.count()).toBe(0);
    expect(await ctx.prisma.journeyStop.count()).toBe(0);
  });

  it('enforces the same rules in the database', async () => {
    const rider = await registerUser(ctx.app);
    const { id } = await save(rider);
    const stop = (data: Record<string, unknown>) =>
      ctx.prisma.journeyStop.create({
        data: { id: randomUUID(), journeyId: id, recordedAt: new Date(), ...data } as never,
      });
    await expect(stop({ kind: 'photo' })).rejects.toThrow();
    await expect(stop({ kind: 'note' })).rejects.toThrow();
    await expect(stop({ kind: 'place', lat: 1 })).rejects.toThrow();
    await expect(stop({ kind: 'note', text: 'x', lat: 1 })).rejects.toThrow();
    await expect(stop({ kind: 'note', text: 'x', lat: 91, lng: 0 })).rejects.toThrow();
    await expect(
      ctx.prisma.journey.update({ where: { id }, data: { endDate: new Date('2020-01-01') } }),
    ).rejects.toThrow();
    await expect(ctx.prisma.journey.update({ where: { id }, data: { distanceKm: -1 } })).rejects.toThrow();
  });
});
