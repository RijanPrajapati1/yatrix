import { currentUser } from '../middlewares/authenticate.js';
import type { activitySchemas } from '../schemas/activity.schema.js';
import type { ActivityService } from '../services/activity.service.js';
import type { Rep, Req } from '../types/http.js';

type S = typeof activitySchemas;

export class ActivityController {
  constructor(private readonly activities: ActivityService) {}

  upsert = async (request: Req<S['upsert']>, reply: Rep<S['upsert']>) => {
    const { activity, created } = await this.activities.upsert(currentUser(request).id, request.body);
    return reply.status(created ? 201 : 200).send(activity);
  };

  uploadPoints = async (request: Req<S['uploadPoints']>) =>
    this.activities.addPoints(currentUser(request).id, request.params.id, request.body.points);

  update = async (request: Req<S['update']>) =>
    this.activities.update(currentUser(request).id, request.params.id, request.body);

  list = async (request: Req<S['list']>) => this.activities.list(currentUser(request).id, request.query);

  get = async (request: Req<S['get']>) => this.activities.get(currentUser(request).id, request.params.id);

  points = async (request: Req<S['points']>) =>
    this.activities.points(currentUser(request).id, request.params.id, request.query);

  remove = async (request: Req<S['remove']>, reply: Rep<S['remove']>) => {
    await this.activities.remove(currentUser(request).id, request.params.id);
    return reply.status(204).send();
  };
}
