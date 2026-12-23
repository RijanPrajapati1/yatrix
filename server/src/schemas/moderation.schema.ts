import { Type } from 'typebox';
import { paginationQuery } from '../utils/pagination.js';
import { ActivityTypeSchema } from './activity.schema.js';
import {
  IdParams,
  NoContent,
  Nullable,
  Paginated,
  Timestamp,
  Uuid,
  errorResponses,
} from './common.schema.js';
import { Group, GroupMember, GroupMessage } from './group.schema.js';
import { JourneyVisibilitySchema, Stop } from './journey.schema.js';
import { UPLOAD_PURPOSES } from './upload.schema.js';

const MiniUser = Type.Object({
  id: Uuid,
  name: Type.String(),
  email: Type.String(),
  avatarUrl: Type.String(),
});

export const AdminJourney = Type.Object({
  id: Uuid,
  title: Type.String(),
  description: Type.String(),
  visibility: JourneyVisibilitySchema,
  startDate: Timestamp,
  endDate: Nullable(Timestamp),
  distanceKm: Type.Number(),
  stopCount: Type.Integer(),
  coverUrl: Nullable(Type.String()),
  createdAt: Timestamp,
  owner: MiniUser,
});

export const AdminJourneyDetail = Type.Object({ ...AdminJourney.properties, stops: Type.Array(Stop) });

export const AdminGroupMessage = Type.Object({
  ...GroupMessage.properties,
  openReports: Type.Integer({ description: 'Open reports riders filed on this message.' }),
});

export const AdminUpload = Type.Object({
  id: Uuid,
  url: Type.String(),
  contentType: Type.String(),
  sizeBytes: Type.Integer(),
  purpose: Nullable(Type.Enum(UPLOAD_PURPOSES)),
  createdAt: Timestamp,
  owner: MiniUser,
  usedIn: Nullable(
    Type.Object(
      {
        kind: Type.Enum([
          'avatar',
          'ride',
          'post',
          'group',
          'place',
          'review',
          'journey',
          'journeyStop',
          'banner',
        ]),
        id: Uuid,
        label: Type.String(),
      },
      { description: 'The first place the photo is shown; null when nothing uses it.' },
    ),
  ),
});

export const PulseInsights = Type.Object({
  totals: Type.Object({ activities: Type.Integer(), distanceKm: Type.Number(), riders: Type.Integer() }),
  week: Type.Object(
    {
      activities: Type.Integer(),
      lastWeekActivities: Type.Integer({ description: 'The 7 days before, for the trend.' }),
      distanceKm: Type.Number(),
      durationSec: Type.Number(),
      elevationGainM: Type.Number(),
    },
    { description: 'The last 7 days.' },
  ),
  byType: Type.Array(
    Type.Object({ type: ActivityTypeSchema, count: Type.Integer(), distanceKm: Type.Number() }),
  ),
  leaders: Type.Array(
    Type.Object({ user: MiniUser, distanceKm: Type.Number(), activities: Type.Integer() }),
    { description: 'Most distance this month, among riders who show their riding stats.' },
  ),
});

export const AdminActivity = Type.Object({
  id: Uuid,
  type: ActivityTypeSchema,
  startTime: Timestamp,
  durationSec: Type.Integer(),
  distanceKm: Type.Number(),
  avgSpeedKmh: Type.Number(),
  maxSpeedKmh: Type.Number(),
  elevationGainM: Type.Number(),
  looksWrong: Type.Boolean({ description: 'Average speed nobody reaches on foot or by bike.' }),
  user: MiniUser,
});

const tags = ['Superadmin'];
const PageQuery = Type.Object(paginationQuery);

export const moderationSchemas = {
  journeys: {
    tags,
    summary: 'Public and followers-only journeys, newest first (private ones are never listed)',
    querystring: Type.Object({
      visibility: Type.Optional(Type.Enum(['public', 'followers'])),
      ...paginationQuery,
    }),
    response: { 200: Paginated(AdminJourney), ...errorResponses(400, 401, 403) },
  },
  journey: {
    tags,
    summary: 'A shared journey and its stops',
    params: IdParams,
    response: { 200: AdminJourneyDetail, ...errorResponses(401, 403, 404) },
  },
  removeJourney: {
    tags,
    summary: 'Remove a shared journey with its route and stops (the owner is notified)',
    params: IdParams,
    response: { 204: NoContent, ...errorResponses(401, 403, 404) },
  },
  removeJourneyStop: {
    tags,
    summary: 'Remove one stop of a shared journey',
    params: Type.Object({ id: Uuid, stopId: Uuid }),
    response: { 204: NoContent, ...errorResponses(401, 403, 404) },
  },
  group: {
    tags,
    summary: 'One group',
    params: IdParams,
    response: { 200: Group, ...errorResponses(401, 403, 404) },
  },
  groupMembers: {
    tags,
    summary: 'A group’s members, in join order',
    params: IdParams,
    querystring: PageQuery,
    response: { 200: Paginated(GroupMember), ...errorResponses(400, 401, 403, 404) },
  },
  groupMessages: {
    tags,
    summary: 'A group’s chat, latest page first (each page oldest to newest)',
    description: 'Direct messages between riders are never available here.',
    params: IdParams,
    querystring: PageQuery,
    response: { 200: Paginated(AdminGroupMessage), ...errorResponses(400, 401, 403, 404) },
  },
  removeGroupMember: {
    tags,
    summary: 'Remove a rider from a group (they can ask to join again)',
    params: Type.Object({ id: Uuid, userId: Uuid }),
    response: { 204: NoContent, ...errorResponses(401, 403, 404, 409) },
  },
  removeGroupMessage: {
    tags,
    summary: 'Remove a message from a group chat',
    params: Type.Object({ id: Uuid, messageId: Uuid }),
    response: { 204: NoContent, ...errorResponses(401, 403, 404) },
  },
  uploads: {
    tags,
    summary: 'Uploaded photos, newest first, with where each is used',
    querystring: Type.Object({ purpose: Type.Optional(Type.Enum(UPLOAD_PURPOSES)), ...paginationQuery }),
    response: { 200: Paginated(AdminUpload), ...errorResponses(400, 401, 403) },
  },
  uploadsSummary: {
    tags,
    summary: 'How many photos are stored and how much space they take',
    response: {
      200: Type.Object({ uploads: Type.Integer(), totalBytes: Type.Integer(), last7Days: Type.Integer() }),
      ...errorResponses(401, 403),
    },
  },
  removeUpload: {
    tags,
    summary: 'Delete a photo everywhere it is used',
    params: IdParams,
    response: { 204: NoContent, ...errorResponses(401, 403, 404) },
  },
  pulse: {
    tags,
    summary: 'Pulse activity totals (routes and live locations stay private)',
    response: { 200: PulseInsights, ...errorResponses(401, 403) },
  },
  activities: {
    tags,
    summary: 'Recent Pulse activities, newest first',
    querystring: PageQuery,
    response: { 200: Paginated(AdminActivity), ...errorResponses(400, 401, 403) },
  },
  removeActivity: {
    tags,
    summary: 'Remove a Pulse activity (for obvious fakes)',
    params: IdParams,
    response: { 204: NoContent, ...errorResponses(401, 403, 404) },
  },
};
