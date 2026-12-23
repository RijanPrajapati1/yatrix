export type JourneyVisibility = 'public' | 'followers';

export const VISIBILITY_LABELS: Record<JourneyVisibility, string> = { public: 'Public', followers: 'Followers' };

/** A shared journey (`GET /superadmin/journeys`). Private journeys are never listed. */
export interface AdminJourney {
  id: string;
  title: string;
  description: string;
  visibility: JourneyVisibility;
  startDate: string;
  endDate: string | null;
  distanceKm: number;
  stopCount: number;
  coverUrl: string | null;
  createdAt: string;
  owner: { id: string; name: string; email: string; avatarUrl: string };
}

export interface JourneyStop {
  id: string;
  journeyId: string;
  kind: 'note' | 'photo' | 'place';
  title: string | null;
  text: string | null;
  photoUrl: string | null;
  placeName: string | null;
  recordedAt: string;
}

export interface AdminJourneyDetail extends AdminJourney {
  stops: JourneyStop[];
}
