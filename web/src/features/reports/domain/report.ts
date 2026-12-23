export const REPORT_STATUSES = ['open', 'resolved', 'dismissed'] as const;
export type ReportStatus = (typeof REPORT_STATUSES)[number];

export const REPORT_REASONS = ['spam', 'harassment', 'unsafe', 'inappropriate', 'other'] as const;
export type ReportReason = (typeof REPORT_REASONS)[number];

export type ReportTargetType = 'post' | 'comment' | 'user' | 'place' | 'journey' | 'groupMessage';

export const STATUS_LABELS: Record<ReportStatus, string> = { open: 'Open', resolved: 'Resolved', dismissed: 'Dismissed' };

export const REASON_LABELS: Record<ReportReason, string> = {
  spam: 'Spam',
  harassment: 'Harassment',
  unsafe: 'Unsafe riding',
  inappropriate: 'Inappropriate',
  other: 'Other',
};

/** "Post by Sita", "Remove post". */
export const TARGET_LABELS: Record<ReportTargetType, { label: string; noun: string }> = {
  post: { label: 'Post', noun: 'post' },
  comment: { label: 'Comment', noun: 'comment' },
  user: { label: 'Profile', noun: 'profile' },
  place: { label: 'Place', noun: 'place' },
  journey: { label: 'Journey', noun: 'journey' },
  groupMessage: { label: 'Group message', noun: 'message' },
};

export const OUTCOME_LABELS: Record<string, string> = {
  removed: 'Removed',
  authorDisabled: 'Author disabled',
  dismissed: 'Dismissed',
};

/** One reported item with its reports (`GET /superadmin/reports`). */
export interface ReportedItem {
  targetType: ReportTargetType;
  targetId: string;
  status: ReportStatus;
  reason: ReportReason;
  reportCount: number;
  firstReportedAt: string;
  lastReportedAt: string;
  preview: string;
  contentExists: boolean;
  author: {
    id: string;
    name: string;
    email: string;
    avatarUrl: string;
    role: string;
    createdAt: string;
    disabledAt: string | null;
  } | null;
  group: { id: string; name: string } | null;
  reports: {
    id: string;
    reason: ReportReason;
    note: string;
    createdAt: string;
    reporter: { id: string; name: string; avatarUrl: string };
  }[];
  resolvedAt: string | null;
  outcome: string | null;
  resolvedBy: { id: string; name: string } | null;
}

export interface ReportsSummary {
  counts: Record<ReportStatus, number>;
  medianMinutesToResolve: number | null;
  resolvedThisMonth: number;
}

export type ReportAction = 'remove' | 'disable-author' | 'dismiss';
