import { currentUser } from '../middlewares/authenticate.js';
import type { moderationSchemas } from '../schemas/moderation.schema.js';
import type { ModerationService } from '../services/moderation.service.js';
import type { Rep, Req } from '../types/http.js';

type S = typeof moderationSchemas;

export class ModerationController {
  constructor(private readonly moderation: ModerationService) {}

  journeys = async (request: Req<S['journeys']>) => this.moderation.journeys(request.query);

  journey = async (request: Req<S['journey']>) => this.moderation.journey(request.params.id);

  removeJourney = async (request: Req<S['removeJourney']>, reply: Rep<S['removeJourney']>) => {
    await this.moderation.removeJourney(currentUser(request), request.params.id);
    return reply.status(204).send();
  };

  removeJourneyStop = async (request: Req<S['removeJourneyStop']>, reply: Rep<S['removeJourneyStop']>) => {
    await this.moderation.removeJourneyStop(currentUser(request), request.params.id, request.params.stopId);
    return reply.status(204).send();
  };

  group = async (request: Req<S['group']>) => this.moderation.group(currentUser(request), request.params.id);

  groupMembers = async (request: Req<S['groupMembers']>) =>
    this.moderation.groupMembers(request.params.id, request.query);

  groupMessages = async (request: Req<S['groupMessages']>) =>
    this.moderation.groupMessages(currentUser(request), request.params.id, request.query);

  removeGroupMember = async (request: Req<S['removeGroupMember']>, reply: Rep<S['removeGroupMember']>) => {
    await this.moderation.removeGroupMember(currentUser(request), request.params.id, request.params.userId);
    return reply.status(204).send();
  };

  removeGroupMessage = async (request: Req<S['removeGroupMessage']>, reply: Rep<S['removeGroupMessage']>) => {
    await this.moderation.removeGroupMessage(
      currentUser(request),
      request.params.id,
      request.params.messageId,
    );
    return reply.status(204).send();
  };

  uploads = async (request: Req<S['uploads']>) => this.moderation.uploads(request.query);

  uploadsSummary = async () => this.moderation.uploadsSummary();

  removeUpload = async (request: Req<S['removeUpload']>, reply: Rep<S['removeUpload']>) => {
    await this.moderation.removeUpload(currentUser(request), request.params.id);
    return reply.status(204).send();
  };

  pulse = async () => this.moderation.pulse();

  activities = async (request: Req<S['activities']>) => this.moderation.activities(request.query);

  removeActivity = async (request: Req<S['removeActivity']>, reply: Rep<S['removeActivity']>) => {
    await this.moderation.removeActivity(currentUser(request), request.params.id);
    return reply.status(204).send();
  };
}
