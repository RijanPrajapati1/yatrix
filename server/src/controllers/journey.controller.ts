import { currentUser } from '../middlewares/authenticate.js';
import type { journeySchemas } from '../schemas/journey.schema.js';
import type { JourneyService } from '../services/journey.service.js';
import type { Rep, Req } from '../types/http.js';

type S = typeof journeySchemas;

export class JourneyController {
  constructor(private readonly journeys: JourneyService) {}

  upsert = async (request: Req<S['upsert']>, reply: Rep<S['upsert']>) => {
    const { journey, created } = await this.journeys.upsert(currentUser(request).id, request.body);
    return reply.status(created ? 201 : 200).send(journey);
  };

  update = async (request: Req<S['update']>) =>
    this.journeys.update(currentUser(request).id, request.params.id, request.body);

  list = async (request: Req<S['list']>) => this.journeys.list(currentUser(request).id, request.query);

  get = async (request: Req<S['get']>) => this.journeys.get(currentUser(request).id, request.params.id);

  points = async (request: Req<S['points']>) =>
    this.journeys.points(currentUser(request).id, request.params.id, request.query);

  uploadPoints = async (request: Req<S['uploadPoints']>) =>
    this.journeys.addPoints(currentUser(request).id, request.params.id, request.body.points);

  upsertStop = async (request: Req<S['upsertStop']>, reply: Rep<S['upsertStop']>) => {
    const { stop, created } = await this.journeys.upsertStop(
      currentUser(request).id,
      request.params.id,
      request.body,
    );
    return reply.status(created ? 201 : 200).send(stop);
  };

  updateStop = async (request: Req<S['updateStop']>) =>
    this.journeys.updateStop(currentUser(request).id, request.params.id, request.params.stopId, request.body);

  removeStop = async (request: Req<S['removeStop']>, reply: Rep<S['removeStop']>) => {
    await this.journeys.removeStop(currentUser(request).id, request.params.id, request.params.stopId);
    return reply.status(204).send();
  };

  remove = async (request: Req<S['remove']>, reply: Rep<S['remove']>) => {
    await this.journeys.remove(currentUser(request).id, request.params.id);
    return reply.status(204).send();
  };
}
