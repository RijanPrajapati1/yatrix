import type { FastifyPluginAsyncTypebox } from '@fastify/type-provider-typebox';
import { ReportController } from '../controllers/report.controller.js';
import { reportSchemas as s } from '../schemas/report.schema.js';

/** POST /api/v1/reports */
const reportRoutes: FastifyPluginAsyncTypebox = async (app) => {
  const c = new ReportController(app.services.report);

  // Enough to flag a run of spam, too few to flood the queue.
  const limited = app.config.rateLimit.enabled ? { rateLimit: { max: 30, timeWindow: 60 * 60_000 } } : {};

  app.post('/reports', { config: limited, schema: s.create }, c.create);
};

export default reportRoutes;
