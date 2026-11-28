import type { FastifyPluginAsyncTypebox } from '@fastify/type-provider-typebox';
import { ActivityController } from '../controllers/activity.controller.js';
import { activitySchemas as s } from '../schemas/activity.schema.js';

/** /api/v1/activities… (tracked walks, runs and rides; every route is the caller's own) */
const activityRoutes: FastifyPluginAsyncTypebox = async (app) => {
  const c = new ActivityController(app.services.activity);

  app.post('/activities', { schema: s.upsert }, c.upsert);
  app.get('/activities', { schema: s.list }, c.list);
  app.get('/activities/:id', { schema: s.get }, c.get);
  app.patch('/activities/:id', { schema: s.update }, c.update);
  app.delete('/activities/:id', { schema: s.remove }, c.remove);
  app.post('/activities/:id/points', { schema: s.uploadPoints }, c.uploadPoints);
  app.get('/activities/:id/points', { schema: s.points }, c.points);
};

export default activityRoutes;
