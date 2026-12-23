import { apiRequest } from '@/core/http/api-client';
import type { Page } from '@/core/http/page';
import type { ReportAction, ReportedItem, ReportReason, ReportsSummary, ReportStatus } from '../domain/report';

export const reportsRepository = {
  queue: (filters: { status: ReportStatus; reason: ReportReason | 'all' }, cursor: string | null) =>
    apiRequest<Page<ReportedItem>>('superadmin/reports', {
      query: { status: filters.status, reason: filters.reason === 'all' ? undefined : filters.reason, cursor, limit: 20 },
    }),
  summary: () => apiRequest<ReportsSummary>('superadmin/reports/summary'),
  act: (item: Pick<ReportedItem, 'targetType' | 'targetId'>, action: ReportAction) =>
    apiRequest<void>(`superadmin/reports/${item.targetType}/${item.targetId}/${action}`, { method: 'POST' }),
};
