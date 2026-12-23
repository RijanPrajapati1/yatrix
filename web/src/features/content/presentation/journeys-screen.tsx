'use client';

import { useState } from 'react';
import Link from 'next/link';
import { Camera, Eye, Globe, MapPin, Route, StickyNote, Trash2, UsersRound } from 'lucide-react';
import { CardToolbar } from '@/shared/ui/card';
import { Badge } from '@/shared/ui/badge';
import { Button } from '@/shared/ui/button';
import { Skeleton } from '@/shared/ui/skeleton';
import { Dialog, DialogBody, DialogContent, DialogFooter } from '@/shared/ui/dialog';
import { DropdownMenuItem, DropdownMenuSeparator } from '@/shared/ui/dropdown-menu';
import { TD, TH, THead, TR, Table } from '@/shared/components/data-table';
import { RowActions } from '@/shared/components/row-actions';
import { Segmented } from '@/shared/components/segmented';
import { ErrorState } from '@/shared/components/states';
import { useConfirmFlow } from '@/shared/components/confirm-dialog';
import { formatDate, formatDateTime, formatNumber } from '@/shared/lib/format';
import { contentRepository } from '../data/content.repository';
import { useJourney, useJourneys, useRemovePart } from '../application/use-content';
import { VISIBILITY_LABELS, type AdminJourney, type JourneyStop, type JourneyVisibility } from '../domain/journey';
import { ListBody } from './list-body';
import { Thumb } from './thumb';
import { useRemoveFlow } from './use-remove-flow';

const STOP_ICONS = { note: StickyNote, photo: Camera, place: MapPin } as const;

const km = (n: number) => n.toLocaleString('en-US', { maximumFractionDigits: 1 });

function dates(j: AdminJourney) {
  const start = formatDate(j.startDate);
  if (!j.endDate) return start;
  const end = formatDate(j.endDate);
  return start === end ? start : `${start} – ${end}`;
}

function VisibilityBadge({ visibility }: { visibility: JourneyVisibility }) {
  return visibility === 'public' ? (
    <Badge tone="primary">
      <Globe /> {VISIBILITY_LABELS.public}
    </Badge>
  ) : (
    <Badge tone="info">
      <UsersRound /> {VISIBILITY_LABELS.followers}
    </Badge>
  );
}

function JourneyDialog({
  journey,
  onClose,
  onRemove,
}: {
  journey: AdminJourney | null;
  onClose: () => void;
  onRemove: (j: AdminJourney) => void;
}) {
  const detail = useJourney(journey?.id ?? null);
  const removeStop = useRemovePart(
    (stop: JourneyStop) => contentRepository.removeJourneyStop(stop.journeyId, stop.id),
    'Stop removed',
  );
  const confirmStop = useConfirmFlow<JourneyStop>(
    (stop) => ({
      title: `Remove the stop “${stop.title || stop.placeName || 'Untitled'}”?`,
      description: 'The stop and its photo are taken off the journey. The rest of the journey stays up.',
    }),
    removeStop,
  );
  const d = detail.data;

  return (
    <Dialog open={!!journey} onOpenChange={(o) => !o && onClose()}>
      {journey && (
        <DialogContent
          className="max-w-2xl"
          title={journey.title}
          description={`by ${journey.owner.name} · ${dates(journey)} · ${km(journey.distanceKm)} km · ${VISIBILITY_LABELS[journey.visibility]}`}
        >
          <DialogBody className="flex flex-col gap-4">
            {journey.coverUrl && <Thumb src={journey.coverUrl} className="aspect-[2/1] w-full rounded-xl" fallback={Route} />}
            {journey.description && <p className="text-sm leading-relaxed whitespace-pre-line text-muted">{journey.description}</p>}
            <div>
              <div className="text-[13px] font-medium">Stops</div>
              {detail.isPending ? (
                <div className="mt-2.5 flex flex-col gap-2">
                  {Array.from({ length: 3 }, (_, i) => (
                    <Skeleton key={i} className="h-14 rounded-xl" />
                  ))}
                </div>
              ) : detail.isError ? (
                <ErrorState error={detail.error} onRetry={() => void detail.refetch()} />
              ) : !d || d.stops.length === 0 ? (
                <p className="mt-1.5 text-sm text-muted">No stops on this journey.</p>
              ) : (
                <ul className="mt-2.5 flex flex-col gap-2">
                  {d.stops.map((stop) => {
                    const Icon = STOP_ICONS[stop.kind];
                    return (
                      <li key={stop.id} className="flex items-start gap-3 rounded-xl border border-border px-3 py-2.5">
                        <span className="mt-0.5 flex size-8 shrink-0 items-center justify-center rounded-lg bg-primary-soft text-primary-ink">
                          <Icon className="size-4" />
                        </span>
                        <div className="min-w-0 flex-1">
                          <div className="truncate text-sm font-medium">{stop.title || stop.placeName || 'Untitled stop'}</div>
                          {stop.text && <p className="line-clamp-2 text-sm text-muted">{stop.text}</p>}
                          <div className="mt-0.5 text-xs text-subtle">{formatDateTime(stop.recordedAt)}</div>
                        </div>
                        {stop.photoUrl && <Thumb src={stop.photoUrl} className="size-12" />}
                        <Button
                          variant="danger-ghost"
                          size="icon-sm"
                          onClick={() => confirmStop.ask(stop)}
                          aria-label={`Remove stop ${stop.title ?? ''}`}
                        >
                          <Trash2 />
                        </Button>
                      </li>
                    );
                  })}
                </ul>
              )}
            </div>
          </DialogBody>
          <DialogFooter className="sm:justify-between">
            <Button variant="danger-ghost" onClick={() => onRemove(journey)}>
              <Trash2 /> Remove journey
            </Button>
            <Button variant="secondary" onClick={onClose}>
              Close
            </Button>
          </DialogFooter>
          {confirmStop.dialog}
        </DialogContent>
      )}
    </Dialog>
  );
}

export function JourneysScreen() {
  const [visibility, setVisibility] = useState<JourneyVisibility | 'all'>('all');
  const [viewing, setViewing] = useState<AdminJourney | null>(null);
  const list = useJourneys(visibility);
  const remove = useRemoveFlow<AdminJourney>('journey', (j) => ({
    title: `Remove “${j.title}”?`,
    description: `${j.owner.name}’s journey, its route and its ${formatNumber(j.stopCount)} stops are deleted, and they are told why. This can’t be undone.`,
  }));

  return (
    <>
      <CardToolbar>
        <Segmented
          ariaLabel="Visibility"
          value={visibility}
          onChange={setVisibility}
          options={[
            { value: 'all' as const, label: 'All shared' },
            { value: 'public' as const, label: 'Public' },
            { value: 'followers' as const, label: 'Followers only' },
          ]}
        />
        <p className="text-xs text-muted">Private journeys stay private: only public and followers-only journeys are listed.</p>
      </CardToolbar>
      <ListBody
        list={list}
        noun="journeys"
        empty={{
          icon: Route,
          title: 'No shared journeys',
          description: 'Journeys riders share publicly or with their followers appear here.',
        }}
      >
        <Table>
          <THead>
            <tr>
              <TH>Journey</TH>
              <TH>Visibility</TH>
              <TH className="hidden md:table-cell">Dates</TH>
              <TH className="text-right">Distance</TH>
              <TH className="hidden text-right sm:table-cell">Stops</TH>
              <TH className="w-12">
                <span className="sr-only">Actions</span>
              </TH>
            </tr>
          </THead>
          <tbody>
            {list.items.map((j) => (
              <TR key={j.id}>
                <TD className="min-w-64">
                  <button type="button" onClick={() => setViewing(j)} className="group flex items-center gap-3 text-left">
                    <Thumb src={j.coverUrl} className="size-10" fallback={Route} />
                    <div className="min-w-0">
                      <div className="truncate font-medium group-hover:underline">{j.title}</div>
                      <div className="truncate text-xs text-muted">
                        by{' '}
                        <Link href={`/users/${j.owner.id}`} className="hover:underline" onClick={(e) => e.stopPropagation()}>
                          {j.owner.name}
                        </Link>
                      </div>
                    </div>
                  </button>
                </TD>
                <TD>
                  <VisibilityBadge visibility={j.visibility} />
                </TD>
                <TD className="hidden whitespace-nowrap text-muted md:table-cell">{dates(j)}</TD>
                <TD className="tabular text-right whitespace-nowrap">{km(j.distanceKm)} km</TD>
                <TD className="tabular hidden text-right sm:table-cell">{formatNumber(j.stopCount)}</TD>
                <TD className="text-right">
                  <RowActions label={`Actions for ${j.title}`}>
                    <DropdownMenuItem onSelect={() => setViewing(j)}>
                      <Eye /> View journey
                    </DropdownMenuItem>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem destructive onSelect={() => remove.ask(j)}>
                      <Trash2 /> Remove journey
                    </DropdownMenuItem>
                  </RowActions>
                </TD>
              </TR>
            ))}
          </tbody>
        </Table>
      </ListBody>
      <JourneyDialog
        journey={viewing}
        onClose={() => setViewing(null)}
        onRemove={(j) => {
          setViewing(null);
          remove.ask(j);
        }}
      />
      {remove.dialog}
    </>
  );
}
