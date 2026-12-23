import { apiRequest } from '@/core/http/api-client';
import type { Page } from '@/core/http/page';
import type { AdminActivity, PulseInsights } from '../domain/pulse';

export const pulseRepository = {
  insights: () => apiRequest<PulseInsights>('superadmin/pulse'),
  activities: (cursor: string | null) =>
    apiRequest<Page<AdminActivity>>('superadmin/activities', { query: { cursor, limit: 20 } }),
  remove: (id: string) => apiRequest<void>(`superadmin/activities/${id}`, { method: 'DELETE' }),
};
