'use client';

import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { useCursorList } from '@/core/query/use-cursor-list';
import { mediaRepository } from '../data/media.repository';
import type { AdminUpload, UploadPurpose } from '../domain/upload';

export const mediaKeys = {
  all: ['media'] as const,
  list: (purpose: UploadPurpose | 'all') => ['media', 'list', purpose] as const,
  summary: ['media', 'summary'] as const,
};

export const useUploads = (purpose: UploadPurpose | 'all') =>
  useCursorList(mediaKeys.list(purpose), (cursor) => mediaRepository.uploads(purpose, cursor));

export const useUploadsSummary = () => useQuery({ queryKey: mediaKeys.summary, queryFn: mediaRepository.summary });

export function useRemoveUpload() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (upload: AdminUpload) => mediaRepository.remove(upload.id),
    onSuccess: () => {
      toast.success('Photo removed everywhere it was used');
      for (const key of [mediaKeys.all, ['content'], ['users'], ['banners'], ['audit-log']]) {
        void qc.invalidateQueries({ queryKey: key });
      }
    },
  });
}
