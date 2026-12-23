'use client';

import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { useCursorList } from '@/core/query/use-cursor-list';
import { pulseRepository } from '../data/pulse.repository';
import type { AdminActivity } from '../domain/pulse';

export const pulseKeys = { all: ['pulse'] as const, insights: ['pulse', 'insights'] as const, list: ['pulse', 'activities'] as const };

export const usePulseInsights = () => useQuery({ queryKey: pulseKeys.insights, queryFn: pulseRepository.insights });
export const useActivities = () => useCursorList(pulseKeys.list, pulseRepository.activities);

export function useRemoveActivity() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (a: AdminActivity) => pulseRepository.remove(a.id),
    onSuccess: () => {
      toast.success('Activity removed');
      void qc.invalidateQueries({ queryKey: pulseKeys.all });
      void qc.invalidateQueries({ queryKey: ['audit-log'] });
    },
  });
}
