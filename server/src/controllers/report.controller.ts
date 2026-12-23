import { currentUser } from '../middlewares/authenticate.js';
import type { reportSchemas } from '../schemas/report.schema.js';
import type { ReportService } from '../services/report.service.js';
import type { Rep, Req } from '../types/http.js';

type S = typeof reportSchemas;

export class ReportController {
  constructor(private readonly reports: ReportService) {}

  create = async (request: Req<S['create']>, reply: Rep<S['create']>) =>
    reply.status(201).send(await this.reports.report(currentUser(request), request.body));

  queue = async (request: Req<S['queue']>) => this.reports.queue(request.query);

  summary = async () => this.reports.summary();

  remove = async (request: Req<S['remove']>, reply: Rep<S['remove']>) => {
    await this.reports.remove(currentUser(request), request.params);
    return reply.status(204).send();
  };

  disableAuthor = async (request: Req<S['disableAuthor']>, reply: Rep<S['disableAuthor']>) => {
    await this.reports.disableAuthor(currentUser(request), request.params);
    return reply.status(204).send();
  };

  dismiss = async (request: Req<S['dismiss']>, reply: Rep<S['dismiss']>) => {
    await this.reports.dismiss(currentUser(request), request.params);
    return reply.status(204).send();
  };
}
