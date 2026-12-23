'use client';

import { useState } from 'react';
import Link from 'next/link';
import {
  Ban,
  CircleCheck,
  Flag,
  MapPin,
  MessageCircle,
  MessagesSquare,
  Newspaper,
  Route,
  ShieldCheck,
  Trash2,
  UserRound,
  X,
} from 'lucide-react';
import { Card, CardToolbar } from '@/shared/ui/card';
import { Badge, type BadgeTone } from '@/shared/ui/badge';
import { Button } from '@/shared/ui/button';
import { Select } from '@/shared/ui/input';
import { Avatar } from '@/shared/ui/avatar';
import { HeroStats, PageHeader } from '@/shared/layout/page-header';
import { Segmented } from '@/shared/components/segmented';
import { EmptyState, ErrorState, LoadMore } from '@/shared/components/states';
import { TableSkeleton } from '@/shared/components/data-table';
import { useConfirmFlow } from '@/shared/components/confirm-dialog';
import { formatDate, formatDuration, formatNumber, timeAgo } from '@/shared/lib/format';
import { cn } from '@/shared/lib/cn';
import { useReportAction, useReportQueue, useReportsSummary } from '../application/use-reports';
import {
  OUTCOME_LABELS,
  REASON_LABELS,
  REPORT_REASONS,
  REPORT_STATUSES,
  STATUS_LABELS,
  TARGET_LABELS,
  type ReportAction,
  type ReportedItem,
  type ReportReason,
  type ReportStatus,
  type ReportTargetType,
} from '../domain/report';

const TARGET_ICONS: Record<ReportTargetType, React.ComponentType<{ className?: string }>> = {
  post: Newspaper,
  comment: MessageCircle,
  user: UserRound,
  place: MapPin,
  journey: Route,
  groupMessage: MessagesSquare,
};

const REASON_TONES: Record<ReportReason, BadgeTone> = {
  spam: 'warning',
  harassment: 'danger',
  unsafe: 'danger',
  inappropriate: 'accent',
  other: 'neutral',
};

const STATUS_TONES: Record<ReportStatus, BadgeTone> = { open: 'accent', resolved: 'success', dismissed: 'neutral' };

const EMPTY: Record<ReportStatus, { title: string; description: string }> = {
  open: { title: 'Nothing to review', description: 'When riders report something in the app, it lands here.' },
  resolved: { title: 'Nothing resolved yet', description: 'Items you remove or whose author you disable are kept here.' },
  dismissed: { title: 'Nothing dismissed', description: 'Reports you dismiss without acting are kept here.' },
};

const keyOf = (item: ReportedItem) => `${item.targetType}:${item.targetId}`;
const authorName = (item: ReportedItem) => item.author?.name ?? 'a deleted rider';
const countLabel = (n: number) => `${formatNumber(n)} report${n === 1 ? '' : 's'}`;

function ReportRow({ item, selected, onSelect }: { item: ReportedItem; selected: boolean; onSelect: () => void }) {
  const Icon = TARGET_ICONS[item.targetType];
  const tone = REASON_TONES[item.reason];
  return (
    <li>
      <button
        type="button"
        onClick={onSelect}
        aria-current={selected || undefined}
        className={cn(
          'flex w-full items-start gap-3 px-4 py-4 text-left transition-colors hover:bg-surface-2/60 sm:px-5',
          selected && 'bg-primary-soft/50 hover:bg-primary-soft/60',
        )}
      >
        <span
          className={cn(
            'flex size-9 shrink-0 items-center justify-center rounded-xl',
            tone === 'danger' ? 'bg-danger-soft text-danger-ink' : 'bg-primary-soft text-primary-ink',
          )}
        >
          <Icon className="size-4" />
        </span>
        <span className="min-w-0 flex-1">
          <span className="flex flex-wrap items-center gap-x-2 gap-y-1">
            <span className="truncate text-sm font-semibold">
              {TARGET_LABELS[item.targetType].label} by {authorName(item)}
            </span>
            <Badge tone={tone}>{REASON_LABELS[item.reason]}</Badge>
            <span className="ml-auto text-xs whitespace-nowrap text-subtle">{timeAgo(item.lastReportedAt)}</span>
          </span>
          <span className="mt-1.5 line-clamp-2 text-sm leading-relaxed text-muted">{item.preview || 'No text'}</span>
          <span className="mt-1.5 flex items-center gap-1.5 text-xs text-muted">
            <Flag className="size-3" /> {countLabel(item.reportCount)}
            {item.group && <> · in {item.group.name}</>}
          </span>
        </span>
      </button>
    </li>
  );
}

function ReportDetail({ item, onAct }: { item: ReportedItem | null; onAct: (action: ReportAction) => void }) {
  if (!item) {
    return (
      <EmptyState icon={ShieldCheck} title="Pick a report" description="Choose an item on the left to see why riders flagged it." />
    );
  }
  const target = TARGET_LABELS[item.targetType];
  const author = item.author;
  const isOpen = item.status === 'open';
  const authorDisabled = !!author?.disabledAt;
  return (
    <>
      <div className="flex flex-wrap items-start justify-between gap-3 px-5 pt-5">
        <div className="min-w-0">
          <h2 className="text-[15px] font-bold">
            {target.label} by {authorName(item)}
          </h2>
          <p className="mt-0.5 text-[13px] text-muted">
            Reported {timeAgo(item.lastReportedAt)} · {countLabel(item.reportCount)}
            {item.group && (
              <>
                {' · '}
                <Link href={`/content/groups/${item.group.id}`} className="font-medium text-primary-ink hover:underline">
                  {item.group.name}
                </Link>
              </>
            )}
          </p>
        </div>
        <Badge tone={STATUS_TONES[item.status]}>{STATUS_LABELS[item.status]}</Badge>
      </div>
      <div className="flex flex-col gap-5 p-5">
        <blockquote
          className={cn(
            'rounded-xl border-l-[3px] border-primary bg-surface-2 px-4 py-3 text-sm leading-relaxed whitespace-pre-line',
            !item.contentExists && 'text-muted',
          )}
        >
          {item.preview || 'No text'}
          {!item.contentExists && <span className="mt-2 block text-xs text-subtle">This {target.noun} has been removed.</span>}
        </blockquote>

        {author && (
          <Link href={`/users/${author.id}`} className="group flex min-w-0 items-center gap-3">
            <Avatar name={author.name} src={author.avatarUrl} size={36} />
            <div className="min-w-0">
              <div className="truncate text-sm font-medium group-hover:underline">{author.name}</div>
              <div className="truncate text-xs text-muted">
                {author.email} · joined {formatDate(author.createdAt)}
                {authorDisabled && <span className="text-danger-ink"> · disabled</span>}
              </div>
            </div>
          </Link>
        )}

        <div>
          <div className="text-[13px] font-medium">Why riders reported it</div>
          <ul className="mt-2.5 flex flex-col gap-3">
            {item.reports.map((r) => (
              <li key={r.id} className="flex items-start gap-2.5">
                <Avatar name={r.reporter.name} src={r.reporter.avatarUrl} size={28} />
                <div className="min-w-0 text-sm">
                  <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
                    <b className="font-semibold">{r.reporter.name}</b>
                    <Badge tone={REASON_TONES[r.reason]}>{REASON_LABELS[r.reason]}</Badge>
                    <span className="text-xs text-subtle">{timeAgo(r.createdAt)}</span>
                  </div>
                  {r.note && <p className="mt-1 text-muted">{r.note}</p>}
                </div>
              </li>
            ))}
          </ul>
        </div>

        {isOpen ? (
          <div className="flex flex-wrap gap-2">
            {item.targetType !== 'user' && item.contentExists && (
              <Button variant="danger" onClick={() => onAct('remove')}>
                <Trash2 /> Remove {target.noun}
              </Button>
            )}
            {author && !authorDisabled && author.role !== 'superadmin' && (
              <Button variant="secondary" onClick={() => onAct('disable-author')}>
                <Ban /> Disable {author.name.split(' ')[0]}
              </Button>
            )}
            <Button variant="ghost" onClick={() => onAct('dismiss')}>
              <X /> Dismiss
            </Button>
          </div>
        ) : (
          <p className="flex items-center gap-2 text-sm text-muted">
            <CircleCheck className="size-4 text-success-ink" />
            {OUTCOME_LABELS[item.outcome ?? ''] ?? STATUS_LABELS[item.status]}
            {item.resolvedBy && <> by {item.resolvedBy.name}</>}
            {item.resolvedAt && <> · {timeAgo(item.resolvedAt)}</>}
          </p>
        )}
      </div>
    </>
  );
}

export function ReportsScreen() {
  const [status, setStatus] = useState<ReportStatus>('open');
  const [reason, setReason] = useState<ReportReason | 'all'>('all');
  const [selectedKey, setSelectedKey] = useState<string | null>(null);
  const list = useReportQueue(status, reason);
  const summary = useReportsSummary();
  const act = useReportAction();
  const s = summary.data;

  const selected = list.items.find((i) => keyOf(i) === selectedKey) ?? list.items[0] ?? null;

  const confirm = useConfirmFlow<{ item: ReportedItem; action: ReportAction }>(
    ({ item, action }) => {
      const target = TARGET_LABELS[item.targetType];
      if (action === 'remove') {
        return {
          title: `Remove this ${target.noun}?`,
          description: `It is deleted for everyone, its ${countLabel(item.reportCount)} are resolved and the riders who reported it are told. This can’t be undone.`,
          confirmLabel: 'Remove',
        };
      }
      if (action === 'disable-author') {
        return {
          title: `Disable ${authorName(item)}?`,
          description:
            'They are signed out everywhere and can’t sign in again until you re-enable them from their profile. Their content stays up.',
          confirmLabel: 'Disable',
        };
      }
      return {
        title: 'Dismiss these reports?',
        description: `The ${target.noun} stays up and nobody is notified.`,
        confirmLabel: 'Dismiss',
      };
    },
    { mutate: (vars, options) => act.mutate(vars, options), isPending: act.isPending },
  );

  return (
    <>
      <PageHeader
        title="Reports"
        description="Posts, comments, profiles, places, journeys and group messages that riders flagged. Review each one, then remove it, disable the author or dismiss the report."
      >
        <HeroStats
          stats={[
            { label: 'Open reports', value: s && formatNumber(s.counts.open) },
            {
              label: 'Median time to resolve',
              value: s && (s.medianMinutesToResolve === null ? '—' : formatDuration(Math.round(s.medianMinutesToResolve))),
            },
            { label: 'Resolved this month', value: s && formatNumber(s.resolvedThisMonth) },
          ]}
        />
      </PageHeader>

      <div className="grid items-start gap-4 xl:grid-cols-[minmax(0,1.15fr)_minmax(0,1fr)]">
        <Card lift className="overflow-hidden">
          <CardToolbar className="justify-between">
            <Segmented
              ariaLabel="Status"
              value={status}
              onChange={(v) => {
                setStatus(v);
                setSelectedKey(null);
              }}
              options={REPORT_STATUSES.map((v) => ({ value: v, label: STATUS_LABELS[v], count: s?.counts[v] }))}
            />
            <Select
              aria-label="Reason"
              className="w-44"
              value={reason}
              onChange={(e) => {
                setReason(e.target.value as ReportReason | 'all');
                setSelectedKey(null);
              }}
            >
              <option value="all">All reasons</option>
              {REPORT_REASONS.map((r) => (
                <option key={r} value={r}>
                  {REASON_LABELS[r]}
                </option>
              ))}
            </Select>
          </CardToolbar>
          {list.isLoading ? (
            <TableSkeleton rows={5} columns={2} />
          ) : list.isError ? (
            <ErrorState error={list.error} onRetry={() => void list.refetch()} />
          ) : list.items.length === 0 ? (
            <EmptyState
              icon={Flag}
              title={reason === 'all' ? EMPTY[status].title : `No ${REASON_LABELS[reason].toLowerCase()} reports here`}
              description={reason === 'all' ? EMPTY[status].description : 'Try another reason or status.'}
            />
          ) : (
            <>
              <ul className="divide-y divide-border">
                {list.items.map((item) => (
                  <ReportRow
                    key={keyOf(item)}
                    item={item}
                    selected={selected !== null && keyOf(item) === keyOf(selected)}
                    onSelect={() => setSelectedKey(keyOf(item))}
                  />
                ))}
              </ul>
              <LoadMore
                count={list.items.length}
                hasMore={list.hasMore}
                loading={list.isLoadingMore}
                onClick={list.loadMore}
                noun="reported items"
              />
            </>
          )}
        </Card>

        {(list.isLoading || selected) && (
          <Card lift className="overflow-hidden xl:sticky xl:top-20">
            <ReportDetail
              key={selected ? keyOf(selected) : 'none'}
              item={list.isLoading ? null : selected}
              onAct={(action) => selected && confirm.ask({ item: selected, action })}
            />
          </Card>
        )}
      </div>
      {confirm.dialog}
    </>
  );
}
