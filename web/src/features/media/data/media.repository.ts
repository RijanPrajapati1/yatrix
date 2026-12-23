import { apiRequest } from '@/core/http/api-client';
import type { Page } from '@/core/http/page';
import type { AdminUpload, UploadPurpose, UploadsSummary } from '../domain/upload';

export const mediaRepository = {
  uploads: (purpose: UploadPurpose | 'all', cursor: string | null) =>
    apiRequest<Page<AdminUpload>>('superadmin/uploads', {
      query: { purpose: purpose === 'all' ? undefined : purpose, cursor, limit: 24 },
    }),
  summary: () => apiRequest<UploadsSummary>('superadmin/uploads/summary'),
  remove: (id: string) => apiRequest<void>(`superadmin/uploads/${id}`, { method: 'DELETE' }),
};
