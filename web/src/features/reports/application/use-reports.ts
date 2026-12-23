'use client';

import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { useCursorList } from '@/core/query/use-cursor-list';
import { reportsRepository } from '../data/reports.repository';
import type { ReportAction, ReportedItem, ReportReason, ReportStatus } from '../domain/report';

export const reportKeys = {
  all: ['reports'] as const,
  list: (status: ReportStatus, reason: ReportReason | 'all') => ['reports', 'list', status, reason] as const,
  summary: ['reports', 'summary'] as const,
};

export const useReportQueue = (status: ReportStatus, reason: ReportReason | 'all') =>
  useCursorList(reportKeys.list(status, reason), (cursor) => reportsRepository.queue({ status, reason }, cursor));

export const useReportsSummary = () =>
  useQuery({ queryKey: reportKeys.summary, queryFn: reportsRepository.summary, staleTime: 60_000 });

const DONE: Record<ReportAction, string> = {
  remove: 'Removed, and the reporters were told',
  'disable-author': 'Author disabled',
  dismiss: 'Reports dismissed',
};

export function useReportAction() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ item, action }: { item: ReportedItem; action: ReportAction }) => reportsRepository.act(item, action),
    onSuccess: (_r, { action }) => {
      toast.success(DONE[action]);
      for (const key of [reportKeys.all, ['content'], ['users'], ['overview'], ['audit-log']]) {
        void qc.invalidateQueries({ queryKey: key });
      }
    },
  });
}
