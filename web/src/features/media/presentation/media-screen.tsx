'use client';

import { useState } from 'react';
import Link from 'next/link';
import { Images, ImageOff, Trash2, UserRound } from 'lucide-react';
import { Card, CardToolbar } from '@/shared/ui/card';
import { Avatar } from '@/shared/ui/avatar';
import { Button } from '@/shared/ui/button';
import { Skeleton } from '@/shared/ui/skeleton';
import { Dialog, DialogBody, DialogContent, DialogFooter } from '@/shared/ui/dialog';
import { HeroStats, PageHeader } from '@/shared/layout/page-header';
import { Segmented } from '@/shared/components/segmented';
import { EmptyState, ErrorState, LoadMore } from '@/shared/components/states';
import { useConfirmFlow } from '@/shared/components/confirm-dialog';
import { formatBytes, formatNumber, timeAgo } from '@/shared/lib/format';
import { useRemoveUpload, useUploads, useUploadsSummary } from '../application/use-media';
import {
  PURPOSE_LABELS,
  UPLOAD_PURPOSES,
  USAGE_LABELS,
  type AdminUpload,
  type UploadPurpose,
} from '../domain/upload';

const kindLabel = (u: AdminUpload) => (u.purpose ? PURPOSE_LABELS[u.purpose] : 'Photo');

/** Where an upload is shown, as a dashboard link when there is a page for it. */
function usageHref(usedIn: NonNullable<AdminUpload['usedIn']>): string | null {
  switch (usedIn.kind) {
    case 'avatar':
      return `/users/${usedIn.id}`;
    case 'group':
      return `/content/groups/${usedIn.id}`;
    case 'post':
      return '/content/posts';
    case 'ride':
      return '/content/rides';
    case 'place':
      return '/content/places';
    case 'review':
      return '/content/reviews';
    case 'journey':
    case 'journeyStop':
      return '/content/journeys';
    case 'banner':
      return '/banners';
  }
}

function Photo({ src, className }: { src: string; className?: string }) {
  const [failed, setFailed] = useState(false);
  if (failed) {
    return (
      <span className={`flex items-center justify-center bg-surface-3 text-subtle ${className ?? ''}`}>
        <ImageOff className="size-5" />
      </span>
    );
  }
  // eslint-disable-next-line @next/next/no-img-element -- rider uploads served by the API
  return <img src={src} alt="" className={`object-cover ${className ?? ''}`} onError={() => setFailed(true)} />;
}

function UploadCard({ upload, onOpen, onRemove }: { upload: AdminUpload; onOpen: () => void; onRemove: () => void }) {
  return (
    <li className="overflow-hidden rounded-2xl border border-border bg-surface shadow-card">
      <button type="button" onClick={onOpen} className="block w-full" aria-label={`Open ${kindLabel(upload)} by ${upload.owner.name}`}>
        <Photo src={upload.url} className="aspect-[4/3] w-full transition hover:brightness-95" />
      </button>
      <div className="flex items-center gap-2.5 px-3 py-2.5">
        <Avatar name={upload.owner.name} src={upload.owner.avatarUrl} size={28} />
        <div className="min-w-0 flex-1">
          <div className="truncate text-[13px] font-medium">{upload.owner.name}</div>
          <div className="truncate text-xs text-muted">
            {kindLabel(upload)} · {formatBytes(upload.sizeBytes)} · {timeAgo(upload.createdAt)}
          </div>
        </div>
        <Button variant="danger-ghost" size="icon-sm" onClick={onRemove} aria-label={`Remove photo by ${upload.owner.name}`}>
          <Trash2 />
        </Button>
      </div>
    </li>
  );
}

function PreviewDialog({
  upload,
  onClose,
  onRemove,
}: {
  upload: AdminUpload | null;
  onClose: () => void;
  onRemove: (u: AdminUpload) => void;
}) {
  const href = upload?.usedIn ? usageHref(upload.usedIn) : null;
  return (
    <Dialog open={!!upload} onOpenChange={(o) => !o && onClose()}>
      {upload && (
        <DialogContent
          className="max-w-2xl"
          title={`${kindLabel(upload)} by ${upload.owner.name}`}
          description={`Uploaded ${timeAgo(upload.createdAt)} · ${formatBytes(upload.sizeBytes)} · ${upload.contentType}`}
        >
          <DialogBody className="flex flex-col gap-4">
            <Photo src={upload.url} className="max-h-[60vh] w-full rounded-xl bg-surface-3 object-contain" />
            <p className="text-sm text-muted">
              Used in:{' '}
              {upload.usedIn ? (
                href ? (
                  <Link href={href} className="font-medium text-primary-ink hover:underline">
                    {USAGE_LABELS[upload.usedIn.kind]}
                    {upload.usedIn.label && ` · ${upload.usedIn.label}`}
                  </Link>
                ) : (
                  USAGE_LABELS[upload.usedIn.kind]
                )
              ) : (
                'nothing right now'
              )}
            </p>
          </DialogBody>
          <DialogFooter className="sm:justify-between">
            <Button asChild variant="ghost">
              <Link href={`/users/${upload.owner.id}`}>
                <UserRound /> Open {upload.owner.name.split(' ')[0]}’s profile
              </Link>
            </Button>
            <div className="flex flex-col-reverse gap-2 sm:flex-row">
              <Button variant="secondary" onClick={onClose}>
                Close
              </Button>
              <Button variant="danger" onClick={() => onRemove(upload)}>
                <Trash2 /> Remove photo
              </Button>
            </div>
          </DialogFooter>
        </DialogContent>
      )}
    </Dialog>
  );
}

export function MediaScreen() {
  const [purpose, setPurpose] = useState<UploadPurpose | 'all'>('all');
  const [opened, setOpened] = useState<AdminUpload | null>(null);
  const list = useUploads(purpose);
  const summary = useUploadsSummary();
  const remove = useRemoveUpload();
  const s = summary.data;

  const confirm = useConfirmFlow<AdminUpload>(
    (u) => ({
      title: 'Remove this photo?',
      description: u.usedIn
        ? `It disappears everywhere it is used, including the ${USAGE_LABELS[u.usedIn.kind].toLowerCase()} it belongs to. This can’t be undone.`
        : 'Nothing uses it right now. The file is deleted for good.',
    }),
    {
      mutate: (u, options) =>
        remove.mutate(u, {
          onSuccess: () => {
            options.onSuccess();
            setOpened(null);
          },
        }),
      isPending: remove.isPending,
    },
  );

  return (
    <>
      <PageHeader
        title="Media"
        description="Every photo riders upload: avatars, ride covers, posts, group covers and places. Remove anything that breaks the guidelines; it disappears everywhere it is used."
      >
        <HeroStats
          stats={[
            { label: 'Uploads', value: s && formatNumber(s.uploads) },
            { label: 'Storage used', value: s && formatBytes(s.totalBytes) },
            { label: 'This week', value: s && formatNumber(s.last7Days) },
          ]}
        />
      </PageHeader>

      <Card lift className="overflow-hidden">
        <CardToolbar>
          <Segmented
            ariaLabel="Used for"
            value={purpose}
            onChange={setPurpose}
            options={[
              { value: 'all' as const, label: 'All' },
              ...UPLOAD_PURPOSES.map((p) => ({ value: p, label: PURPOSE_LABELS[p] })),
            ]}
          />
        </CardToolbar>
        {list.isLoading ? (
          <ul className="grid grid-cols-2 gap-3 p-4 sm:grid-cols-[repeat(auto-fill,minmax(200px,1fr))] sm:gap-4">
            {Array.from({ length: 8 }, (_, i) => (
              <li key={i}>
                <Skeleton className="aspect-[4/3] w-full rounded-2xl" />
              </li>
            ))}
          </ul>
        ) : list.isError ? (
          <ErrorState error={list.error} onRetry={() => void list.refetch()} />
        ) : list.items.length === 0 ? (
          <EmptyState
            icon={Images}
            title={purpose === 'all' ? 'No photos yet' : `No ${PURPOSE_LABELS[purpose].toLowerCase()} photos`}
            description="Photos riders upload from the app appear here."
          />
        ) : (
          <>
            <ul className="grid grid-cols-2 gap-3 p-4 sm:grid-cols-[repeat(auto-fill,minmax(200px,1fr))] sm:gap-4">
              {list.items.map((u) => (
                <UploadCard key={u.id} upload={u} onOpen={() => setOpened(u)} onRemove={() => confirm.ask(u)} />
              ))}
            </ul>
            <LoadMore
              count={list.items.length}
              hasMore={list.hasMore}
              loading={list.isLoadingMore}
              onClick={list.loadMore}
              noun="uploads"
            />
          </>
        )}
      </Card>
      <PreviewDialog upload={opened} onClose={() => setOpened(null)} onRemove={confirm.ask} />
      {confirm.dialog}
    </>
  );
}
