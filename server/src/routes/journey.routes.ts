import type { FastifyPluginAsyncTypebox } from '@fastify/type-provider-typebox';
import { JourneyController } from '../controllers/journey.controller.js';
import { journeySchemas as s } from '../schemas/journey.schema.js';

/** /api/v1/journeys… (multi-day trips with a route and stops; writes are the owner's, reads follow the visibility) */
const journeyRoutes: FastifyPluginAsyncTypebox = async (app) => {
  const c = new JourneyController(app.services.journey);

  app.post('/journeys', { schema: s.upsert }, c.upsert);
  app.get('/journeys', { schema: s.list }, c.list);
  app.get('/journeys/:id', { schema: s.get }, c.get);
  app.patch('/journeys/:id', { schema: s.update }, c.update);
  app.delete('/journeys/:id', { schema: s.remove }, c.remove);
  app.post('/journeys/:id/points', { schema: s.uploadPoints }, c.uploadPoints);
  app.get('/journeys/:id/points', { schema: s.points }, c.points);
  app.post('/journeys/:id/stops', { schema: s.upsertStop }, c.upsertStop);
  app.patch('/journeys/:id/stops/:stopId', { schema: s.updateStop }, c.updateStop);
  app.delete('/journeys/:id/stops/:stopId', { schema: s.removeStop }, c.removeStop);
};

export default journeyRoutes;
