import { Type } from 'typebox';
import { REPORT_REASONS, REPORT_STATUSES, REPORT_TARGET_TYPES } from '../constants/enums.js';
import { paginationQuery } from '../utils/pagination.js';
import { Nullable, NoContent, Timestamp, Uuid, UserRoleSchema, errorResponses } from './common.schema.js';

export const ReportTargetTypeSchema = Type.Enum(REPORT_TARGET_TYPES);
export const ReportReasonSchema = Type.Enum(REPORT_REASONS);
export const ReportStatusSchema = Type.Enum(REPORT_STATUSES);

export const CreateReportBody = Type.Object(
  {
    targetType: ReportTargetTypeSchema,
    targetId: Uuid,
    reason: ReportReasonSchema,
    note: Type.Optional(Type.String({ maxLength: 500, description: 'What is wrong, in the rider’s words.' })),
  },
  { additionalProperties: false },
);

/** What the reporter gets back. */
export const Report = Type.Object({
  id: Uuid,
  targetType: ReportTargetTypeSchema,
  targetId: Uuid,
  reason: ReportReasonSchema,
  status: ReportStatusSchema,
  createdAt: Timestamp,
});

/** One reported item in the superadmin queue, with the reports behind it. */
export const ReportedItem = Type.Object({
  targetType: ReportTargetTypeSchema,
  targetId: Uuid,
  status: ReportStatusSchema,
  reason: Type.String({ description: 'The most common reason among its reports.' }),
  reportCount: Type.Integer(),
  firstReportedAt: Timestamp,
  lastReportedAt: Timestamp,
  preview: Type.String({ description: 'The item’s text when it was last reported.' }),
  contentExists: Type.Boolean({ description: 'False once the item has been removed.' }),
  author: Nullable(
    Type.Object({
      id: Uuid,
      name: Type.String(),
      email: Type.String(),
      avatarUrl: Type.String(),
      role: UserRoleSchema,
      createdAt: Timestamp,
      disabledAt: Nullable(Timestamp),
    }),
  ),
  group: Nullable(Type.Object({ id: Uuid, name: Type.String() }, { description: 'For group messages.' })),
  reports: Type.Array(
    Type.Object({
      id: Uuid,
      reason: ReportReasonSchema,
      note: Type.String(),
      createdAt: Timestamp,
      reporter: Type.Object({ id: Uuid, name: Type.String(), avatarUrl: Type.String() }),
    }),
    { description: 'Newest first, at most 20.' },
  ),
  resolvedAt: Nullable(Timestamp),
  outcome: Nullable(Type.String({ description: 'removed, authorDisabled or dismissed.' })),
  resolvedBy: Nullable(Type.Object({ id: Uuid, name: Type.String() })),
});

export const ReportsSummary = Type.Object({
  counts: Type.Object(
    { open: Type.Integer(), resolved: Type.Integer(), dismissed: Type.Integer() },
    { description: 'Reported items (not reports) per status.' },
  ),
  medianMinutesToResolve: Nullable(Type.Number({ description: 'Over reports closed in the last 30 days.' })),
  resolvedThisMonth: Type.Integer(),
});

const TargetParams = Type.Object({ targetType: ReportTargetTypeSchema, targetId: Uuid });
const tags = ['Superadmin'];

export const reportSchemas = {
  create: {
    tags: ['Reports'],
    summary: 'Report a post, comment, profile, place, journey or group message',
    description:
      'Sent to the superadmin team. Reporting the same item again updates your earlier report. You cannot report your own content.',
    body: CreateReportBody,
    response: { 201: Report, ...errorResponses(400, 401, 404, 409, 429) },
  },
  queue: {
    tags,
    summary: 'Reported items, most recently reported first',
    querystring: Type.Object({
      status: Type.Optional(ReportStatusSchema),
      reason: Type.Optional(ReportReasonSchema),
      ...paginationQuery,
    }),
    response: {
      200: Type.Object({ items: Type.Array(ReportedItem), nextCursor: Nullable(Type.String()) }),
      ...errorResponses(400, 401, 403),
    },
  },
  summary: {
    tags,
    summary: 'Report counts and how fast they are resolved',
    response: { 200: ReportsSummary, ...errorResponses(401, 403) },
  },
  remove: {
    tags,
    summary: 'Remove a reported item and resolve its reports (reporters are told)',
    params: TargetParams,
    response: { 204: NoContent, ...errorResponses(401, 403, 404, 409) },
  },
  disableAuthor: {
    tags,
    summary: 'Disable the author of a reported item and resolve its reports',
    params: TargetParams,
    response: { 204: NoContent, ...errorResponses(401, 403, 404, 409) },
  },
  dismiss: {
    tags,
    summary: 'Dismiss the reports on an item without acting on it',
    params: TargetParams,
    response: { 204: NoContent, ...errorResponses(401, 403, 404) },
  },
};
