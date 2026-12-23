export const UPLOAD_PURPOSES = ['avatar', 'rideCover', 'post', 'groupCover', 'place', 'other'] as const;
export type UploadPurpose = (typeof UPLOAD_PURPOSES)[number];

export const PURPOSE_LABELS: Record<UploadPurpose, string> = {
  avatar: 'Avatar',
  rideCover: 'Ride cover',
  post: 'Post',
  groupCover: 'Group cover',
  place: 'Place',
  other: 'Other',
};

export type UsageKind = 'avatar' | 'ride' | 'post' | 'group' | 'place' | 'review' | 'journey' | 'journeyStop' | 'banner';

export const USAGE_LABELS: Record<UsageKind, string> = {
  avatar: 'Profile photo',
  ride: 'Ride',
  post: 'Post',
  group: 'Group',
  place: 'Place',
  review: 'Place review',
  journey: 'Journey',
  journeyStop: 'Journey stop',
  banner: 'Banner',
};

/** A photo a rider uploaded (`GET /superadmin/uploads`). */
export interface AdminUpload {
  id: string;
  url: string;
  contentType: string;
  sizeBytes: number;
  purpose: UploadPurpose | null;
  createdAt: string;
  owner: { id: string; name: string; email: string; avatarUrl: string };
  usedIn: { kind: UsageKind; id: string; label: string } | null;
}

export interface UploadsSummary {
  uploads: number;
  totalBytes: number;
  last7Days: number;
}
