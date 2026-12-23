export type ActivityType = 'walking' | 'running' | 'cycling';

export const ACTIVITY_LABELS: Record<ActivityType, string> = { walking: 'Walk', running: 'Run', cycling: 'Ride' };

interface MiniUser {
  id: string;
  name: string;
  email: string;
  avatarUrl: string;
}

/** `GET /superadmin/pulse`. */
export interface PulseInsights {
  totals: { activities: number; distanceKm: number; riders: number };
  week: {
    activities: number;
    lastWeekActivities: number;
    distanceKm: number;
    durationSec: number;
    elevationGainM: number;
  };
  byType: { type: ActivityType; count: number; distanceKm: number }[];
  leaders: { user: MiniUser; distanceKm: number; activities: number }[];
}

/** `GET /superadmin/activities`. */
export interface AdminActivity {
  id: string;
  type: ActivityType;
  startTime: string;
  durationSec: number;
  distanceKm: number;
  avgSpeedKmh: number;
  maxSpeedKmh: number;
  elevationGainM: number;
  looksWrong: boolean;
  user: MiniUser;
}
