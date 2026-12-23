import { randomUUID } from 'node:crypto';
import type { InjectOptions } from 'fastify';
import { describe, expect, it } from 'vitest';
import { useTestApp } from './helpers/context.js';
import { registerSuperadmin, registerUser, type TestUser } from './helpers/factories.js';

const ctx = useTestApp();
const inject = (options: InjectOptions) => ctx.app.inject(options);
const admin = (headers: TestUser['headers']) => ({
  get: (url: string) => inject({ method: 'GET', url: `/api/v1/superadmin${url}`, headers }),
  post: (url: string) => inject({ method: 'POST', url: `/api/v1/superadmin${url}`, headers }),
  del: (url: string) => inject({ method: 'DELETE', url: `/api/v1/superadmin${url}`, headers }),
});

async function auditActions(): Promise<string[]> {
  const rows = await ctx.prisma.adminAuditLog.findMany({ select: { action: true } });
  return rows.map((row) => row.action);
}

async function notificationsOf(userId: string) {
  return ctx.prisma.notification.findMany({
    where: { recipientId: userId },
    select: { type: true, title: true },
  });
}

async function createPost(user: TestUser, text: string) {
  const res = await inject({
    method: 'POST',
    url: '/api/v1/posts',
    headers: user.headers,
    payload: { text },
  });
  expect(res.statusCode, res.body).toBe(201);
  return res.json() as { id: string };
}

const report = (user: TestUser, payload: Record<string, unknown>) =>
  inject({ method: 'POST', url: '/api/v1/reports', headers: user.headers, payload });

describe('reports', () => {
  it('queues reports per item, and removing the item resolves them and thanks the reporters', async () => {
    const boss = await registerSuperadmin(ctx.app, ctx.prisma);
    const author = await registerUser(ctx.app, { name: 'Spammy Sam' });
    const a = await registerUser(ctx.app);
    const b = await registerUser(ctx.app);
    const post = await createPost(author, 'Buy cheap followers now');

    const first = await report(a, { targetType: 'post', targetId: post.id, reason: 'spam', note: 'ad' });
    expect(first.statusCode, first.body).toBe(201);
    expect(first.json()).toMatchObject({ status: 'open', reason: 'spam' });
    // Reporting again updates the earlier report rather than counting twice.
    expect((await report(a, { targetType: 'post', targetId: post.id, reason: 'spam' })).statusCode).toBe(201);
    await report(b, { targetType: 'post', targetId: post.id, reason: 'harassment' });

    const self = await report(author, { targetType: 'post', targetId: post.id, reason: 'spam' });
    expect(self.json().error.code).toBe('CANNOT_REPORT_SELF');
    const missing = await report(a, { targetType: 'post', targetId: randomUUID(), reason: 'spam' });
    expect(missing.json().error.code).toBe('TARGET_NOT_FOUND');

    const api = admin(boss.headers);
    const queue = (await api.get('/reports?status=open')).json();
    expect(queue.items).toHaveLength(1);
    expect(queue.items[0]).toMatchObject({
      targetType: 'post',
      targetId: post.id,
      reportCount: 2,
      preview: 'Buy cheap followers now',
      contentExists: true,
      author: { id: author.id },
    });
    expect((await api.get('/reports/summary')).json().counts).toEqual({ open: 1, resolved: 0, dismissed: 0 });

    // Riders cannot see the queue.
    expect((await admin(a.headers).get('/reports')).statusCode).toBe(403);

    expect((await api.post(`/reports/post/${post.id}/remove`)).statusCode).toBe(204);
    const gone = await inject({ method: 'GET', url: `/api/v1/posts/${post.id}`, headers: a.headers });
    expect(gone.statusCode).toBe(404);

    const resolved = (await api.get('/reports?status=resolved')).json();
    expect(resolved.items[0]).toMatchObject({
      contentExists: false,
      outcome: 'removed',
      resolvedBy: { id: boss.id },
    });
    expect((await api.get('/reports?status=open')).json().items).toHaveLength(0);
    expect(await notificationsOf(a.id)).toEqual([expect.objectContaining({ type: 'moderation' })]);
    expect(await auditActions()).toContain('report.removed');

    // Nothing left open to act on.
    expect((await api.post(`/reports/post/${post.id}/dismiss`)).statusCode).toBe(404);
  });

  it('disables the author of a reported profile, or dismisses quietly', async () => {
    const boss = await registerSuperadmin(ctx.app, ctx.prisma);
    const troll = await registerUser(ctx.app);
    const victim = await registerUser(ctx.app);
    const api = admin(boss.headers);

    await report(victim, { targetType: 'user', targetId: troll.id, reason: 'harassment' });
    expect((await api.post(`/reports/user/${troll.id}/remove`)).json().error.code).toBe(
      'CANNOT_REMOVE_PROFILE',
    );
    expect((await api.post(`/reports/user/${troll.id}/disable-author`)).statusCode).toBe(204);
    const user = await ctx.prisma.user.findUniqueOrThrow({ where: { id: troll.id } });
    expect(user.disabledAt).not.toBeNull();
    expect(user.disabledReason).toBe('Reported for harassment');

    const post = await createPost(victim, 'Fine post');
    await report(boss, { targetType: 'post', targetId: post.id, reason: 'other' });
    expect((await api.post(`/reports/post/${post.id}/dismiss`)).statusCode).toBe(204);
    expect((await api.get('/reports/summary')).json().counts).toEqual({ open: 0, resolved: 1, dismissed: 1 });
    expect(await notificationsOf(boss.id)).toEqual([]);
  });
});

describe('journeys', () => {
  it('lists shared journeys only, and removes a stop or the whole journey', async () => {
    const boss = await registerSuperadmin(ctx.app, ctx.prisma);
    const rider = await registerUser(ctx.app);
    const save = async (visibility: string) => {
      const res = await inject({
        method: 'POST',
        url: '/api/v1/journeys',
        headers: rider.headers,
        payload: {
          id: randomUUID(),
          title: `${visibility} trip`,
          startDate: '2026-11-01T06:00:00.000Z',
          visibility,
          distanceKm: 12,
        },
      });
      expect(res.statusCode, res.body).toBe(201);
      return res.json() as { id: string };
    };
    const shared = await save('public');
    await save('followers');
    await save('private');
    const stopId = randomUUID();
    await inject({
      method: 'POST',
      url: `/api/v1/journeys/${shared.id}/stops`,
      headers: rider.headers,
      payload: {
        id: stopId,
        kind: 'note',
        title: 'Lunch',
        text: 'Dal bhat',
        recordedAt: '2026-11-01T12:00:00.000Z',
      },
    });

    const api = admin(boss.headers);
    expect((await api.get('/journeys')).json().items).toHaveLength(2);
    expect((await api.get('/journeys?visibility=public')).json().items).toHaveLength(1);

    const detail = (await api.get(`/journeys/${shared.id}`)).json();
    expect(detail).toMatchObject({ stopCount: 1, owner: { id: rider.id } });
    expect(detail.stops.map((s: { id: string }) => s.id)).toEqual([stopId]);

    expect((await api.del(`/journeys/${shared.id}/stops/${stopId}`)).statusCode).toBe(204);
    expect((await api.get(`/journeys/${shared.id}`)).json()).toMatchObject({ stopCount: 0, stops: [] });

    expect((await api.del(`/journeys/${shared.id}`)).statusCode).toBe(204);
    expect((await api.get(`/journeys/${shared.id}`)).statusCode).toBe(404);
    expect(await notificationsOf(rider.id)).toEqual([expect.objectContaining({ type: 'moderation' })]);
    expect(await auditActions()).toEqual(expect.arrayContaining(['journey.delete', 'journey.stop.delete']));
  });
});

describe('groups', () => {
  it('shows members and chat, removes a message or a member, but never the owner', async () => {
    const boss = await registerSuperadmin(ctx.app, ctx.prisma);
    const owner = await registerUser(ctx.app);
    const rider = await registerUser(ctx.app);
    const group = (
      await inject({
        method: 'POST',
        url: '/api/v1/groups',
        headers: owner.headers,
        payload: { name: 'Valley Riders', description: 'Weekend loops' },
      })
    ).json();
    await inject({ method: 'POST', url: `/api/v1/groups/${group.id}/join`, headers: rider.headers });
    const message = (
      await inject({
        method: 'POST',
        url: `/api/v1/groups/${group.id}/messages`,
        headers: rider.headers,
        payload: { text: 'rude words' },
      })
    ).json();
    await report(owner, { targetType: 'groupMessage', targetId: message.id, reason: 'harassment' });

    const api = admin(boss.headers);
    expect((await api.get(`/groups/${group.id}`)).json()).toMatchObject({
      name: 'Valley Riders',
      memberCount: 2,
    });
    expect((await api.get(`/groups/${group.id}/members`)).json().items).toHaveLength(2);
    const chat = (await api.get(`/groups/${group.id}/messages`)).json();
    expect(chat.items[0]).toMatchObject({ id: message.id, text: 'rude words', openReports: 1 });

    const queue = (await api.get('/reports')).json();
    expect(queue.items[0]).toMatchObject({
      targetType: 'groupMessage',
      group: { id: group.id, name: 'Valley Riders' },
    });

    expect((await api.del(`/groups/${group.id}/messages/${message.id}`)).statusCode).toBe(204);
    expect((await api.get(`/groups/${group.id}/messages`)).json().items).toHaveLength(0);

    expect((await api.del(`/groups/${group.id}/members/${owner.id}`)).json().error.code).toBe(
      'CANNOT_REMOVE_OWNER',
    );
    expect((await api.del(`/groups/${group.id}/members/${rider.id}`)).statusCode).toBe(204);
    expect((await api.get(`/groups/${group.id}`)).json().memberCount).toBe(1);
  });
});

describe('media library', () => {
  it('lists uploads with where they are used, and removing one clears the reference', async () => {
    const boss = await registerSuperadmin(ctx.app, ctx.prisma);
    const rider = await registerUser(ctx.app, { name: 'Photo Rider' });
    const upload = await ctx.prisma.upload.create({
      data: {
        ownerId: rider.id,
        storageKey: 'abc.jpg',
        contentType: 'image/jpeg',
        sizeBytes: 2048,
        purpose: 'avatar',
      },
    });
    await ctx.prisma.user.update({
      where: { id: rider.id },
      data: { avatarUrl: `${ctx.config.publicUrl}/uploads/abc.jpg` },
    });

    const api = admin(boss.headers);
    const list = (await api.get('/uploads')).json();
    expect(list.items).toHaveLength(1);
    expect(list.items[0]).toMatchObject({
      id: upload.id,
      purpose: 'avatar',
      owner: { id: rider.id },
      usedIn: { kind: 'avatar', id: rider.id },
    });
    expect((await api.get('/uploads?purpose=post')).json().items).toHaveLength(0);
    expect((await api.get('/uploads/summary')).json()).toMatchObject({
      uploads: 1,
      totalBytes: 2048,
      last7Days: 1,
    });

    expect((await api.del(`/uploads/${upload.id}`)).statusCode).toBe(204);
    expect((await api.get('/uploads')).json().items).toHaveLength(0);
    const user = await ctx.prisma.user.findUniqueOrThrow({ where: { id: rider.id } });
    expect(user.avatarUrl).toBe('');
    expect(await auditActions()).toContain('upload.delete');
  });
});

describe('pulse', () => {
  it('sums activities, flags impossible speeds and removes an activity', async () => {
    const boss = await registerSuperadmin(ctx.app, ctx.prisma);
    const rider = await registerUser(ctx.app);
    const save = async (overrides: Record<string, unknown>) => {
      const start = new Date(Date.now() - 86_400_000);
      const res = await inject({
        method: 'POST',
        url: '/api/v1/activities',
        headers: rider.headers,
        payload: {
          id: randomUUID(),
          type: 'running',
          startTime: start.toISOString(),
          endTime: new Date(start.getTime() + 1_800_000).toISOString(),
          durationSec: 1800,
          distanceKm: 5,
          avgSpeedKmh: 10,
          maxSpeedKmh: 14,
          avgPaceMinKm: 6,
          steps: 6000,
          calories: 300,
          elevationGainM: 40,
          ...overrides,
        },
      });
      expect(res.statusCode, res.body).toBe(201);
      return res.json() as { id: string };
    };
    await save({});
    const fake = await save({ type: 'cycling', distanceKm: 60, avgSpeedKmh: 120 });

    const api = admin(boss.headers);
    const pulse = (await api.get('/pulse')).json();
    expect(pulse.totals).toMatchObject({ activities: 2, distanceKm: 65, riders: 1 });
    expect(pulse.week.activities).toBe(2);
    expect(pulse.byType).toEqual(
      expect.arrayContaining([expect.objectContaining({ type: 'cycling', count: 1, distanceKm: 60 })]),
    );
    expect(pulse.leaders[0]).toMatchObject({ user: { id: rider.id }, distanceKm: 65, activities: 2 });

    const activities = (await api.get('/activities')).json().items as Array<{
      id: string;
      looksWrong: boolean;
    }>;
    expect(activities.find((a) => a.id === fake.id)?.looksWrong).toBe(true);
    expect(activities.filter((a) => a.looksWrong)).toHaveLength(1);

    expect((await api.del(`/activities/${fake.id}`)).statusCode).toBe(204);
    expect((await api.get('/pulse')).json().totals.activities).toBe(1);
    expect(await auditActions()).toContain('activity.delete');
  });
});
