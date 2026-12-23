'use client';

import Link from 'next/link';
import { Activity, Bike, Footprints, Mountain, PersonStanding, Route, Timer, Trash2, Trophy } from 'lucide-react';
import { Card, CardHeader } from '@/shared/ui/card';
import { Badge } from '@/shared/ui/badge';
import { Button } from '@/shared/ui/button';
import { Skeleton } from '@/shared/ui/skeleton';
import { HeroStats, PageHeader } from '@/shared/layout/page-header';
import { TD, TH, THead, TR, Table } from '@/shared/components/data-table';
import { UserCell } from '@/shared/components/user-cell';
import { EmptyState } from '@/shared/components/states';
import { useConfirmFlow } from '@/shared/components/confirm-dialog';
import { ListBody } from '@/features/content/presentation/list-body';
import { formatDateTime, formatNumber, formatSeconds } from '@/shared/lib/format';
import { cn } from '@/shared/lib/cn';
import { useActivities, usePulseInsights, useRemoveActivity } from '../application/use-pulse';
import { ACTIVITY_LABELS, type ActivityType, type AdminActivity, type PulseInsights } from '../domain/pulse';

const TYPE_ICONS: Record<ActivityType, React.ComponentType<{ className?: string }>> = {
  walking: Footprints,
  running: PersonStanding,
  cycling: Bike,
};
const TYPES: ActivityType[] = ['cycling', 'running', 'walking'];

const km = (n: number) => formatNumber(Math.round(n));
const oneDecimal = (n: number) => n.toLocaleString('en-US', { maximumFractionDigits: 1 });

function WeekTile({
  label,
  icon: Icon,
  value,
  hint,
}: {
  label: string;
  icon: React.ComponentType<{ className?: string }>;
  value: React.ReactNode;
  hint: React.ReactNode;
}) {
  return (
    <div className="flex flex-col gap-3 rounded-2xl border border-border bg-surface p-4 shadow-card">
      <div className="flex items-center justify-between gap-2">
        <span className="text-[13px] font-medium text-muted">{label}</span>
        <span className="flex size-8 items-center justify-center rounded-lg bg-primary-soft text-primary-ink">
          <Icon className="size-4" />
        </span>
      </div>
      <div className="tabular text-[28px] leading-none font-semibold tracking-tight">{value}</div>
      <div className="min-h-4 text-xs text-muted">{hint}</div>
    </div>
  );
}

function ThisWeek({ data }: { data: PulseInsights | undefined }) {
  if (!data) {
    return (
      <section aria-label="This week" className="grid grid-cols-2 gap-3 sm:gap-4 xl:grid-cols-4">
        {Array.from({ length: 4 }, (_, i) => (
          <Skeleton key={i} className="h-[122px] rounded-2xl" />
        ))}
      </section>
    );
  }
  const w = data.week;
  const per = w.activities || 1;
  const trend =
    w.lastWeekActivities === 0
      ? w.activities > 0
        ? 'None the week before'
        : 'No activities this week'
      : (() => {
          const pct = Math.round(((w.activities - w.lastWeekActivities) / w.lastWeekActivities) * 100);
          return (
            <span className={pct >= 0 ? 'text-success-ink' : 'text-danger-ink'}>
              {pct >= 0 ? '+' : ''}
              {pct}% on last week
            </span>
          );
        })();
  return (
    <section aria-label="This week" className="grid grid-cols-2 gap-3 sm:gap-4 xl:grid-cols-4">
      <WeekTile label="Activities this week" icon={Activity} value={formatNumber(w.activities)} hint={trend} />
      <WeekTile
        label="Distance this week"
        icon={Route}
        value={`${km(w.distanceKm)} km`}
        hint={w.activities ? `${oneDecimal(w.distanceKm / per)} km per activity` : '—'}
      />
      <WeekTile
        label="Time moving"
        icon={Timer}
        value={`${formatNumber(Math.round(w.durationSec / 3600))} h`}
        hint={w.activities ? `${formatSeconds(w.durationSec / per)} per activity` : '—'}
      />
      <WeekTile label="Climbing" icon={Mountain} value={`${km(w.elevationGainM)} m`} hint="Elevation gained this week" />
    </section>
  );
}

function ByType({ data }: { data: PulseInsights | undefined }) {
  const rows = TYPES.map((type) => data?.byType.find((t) => t.type === type) ?? { type, count: 0, distanceKm: 0 });
  const total = rows.reduce((n, r) => n + r.count, 0);
  return (
    <Card lift className="flex flex-col">
      <CardHeader
        title="Activities by type"
        description="All time"
        action={data && <span className="tabular text-sm font-semibold">{formatNumber(total)}</span>}
      />
      <div className="flex flex-1 flex-col justify-center gap-4 px-5 pt-4 pb-5">
        {!data
          ? Array.from({ length: 3 }, (_, i) => <Skeleton key={i} className="h-8" />)
          : rows.map((r) => {
              const Icon = TYPE_ICONS[r.type];
              const pct = total ? Math.round((r.count / total) * 100) : 0;
              return (
                <div key={r.type} className="flex flex-col gap-1.5">
                  <div className="flex items-baseline justify-between gap-2 text-[13px]">
                    <span className="flex items-center gap-2 font-medium">
                      <Icon className="size-4 text-primary-ink" /> {ACTIVITY_LABELS[r.type]}s
                    </span>
                    <span className="tabular text-muted">
                      <b className="font-medium text-foreground">{formatNumber(r.count)}</b>
                      <span className="ml-1.5 text-xs">
                        {pct}% · {km(r.distanceKm)} km
                      </span>
                    </span>
                  </div>
                  <div className="h-2 overflow-hidden rounded-full bg-surface-3">
                    <div className="h-full rounded-full bg-primary" style={{ width: `${pct}%` }} />
                  </div>
                </div>
              );
            })}
      </div>
    </Card>
  );
}

function Leaders({ data }: { data: PulseInsights | undefined }) {
  return (
    <Card lift className="flex flex-col">
      <CardHeader title="Longest this month" description="Riders who show their riding stats on their profile" />
      {!data ? (
        <div className="flex flex-col gap-3 p-5">
          {Array.from({ length: 4 }, (_, i) => (
            <Skeleton key={i} className="h-10" />
          ))}
        </div>
      ) : data.leaders.length === 0 ? (
        <EmptyState compact icon={Trophy} title="No activities this month" description="Riders who track with Pulse show up here." />
      ) : (
        <ul className="flex flex-col gap-1 px-3 pt-3 pb-4">
          {data.leaders.map((l, i) => (
            <li key={l.user.id}>
              <Link href={`/users/${l.user.id}`} className="flex items-center gap-3 rounded-xl px-2 py-2 transition-colors hover:bg-surface-2">
                <span
                  className={cn(
                    'tabular flex size-7 shrink-0 items-center justify-center rounded-full text-xs font-semibold',
                    i === 0 ? 'bg-accent-soft text-accent-ink' : 'bg-surface-3 text-muted',
                  )}
                >
                  {i + 1}
                </span>
                <UserCell
                  className="flex-1"
                  name={l.user.name}
                  avatarUrl={l.user.avatarUrl}
                  secondary={`${formatNumber(l.activities)} activit${l.activities === 1 ? 'y' : 'ies'}`}
                />
                <span className="text-right">
                  <span className="tabular block text-sm font-semibold">{km(l.distanceKm)}</span>
                  <span className="block text-[11px] text-subtle">km</span>
                </span>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </Card>
  );
}

function RecentActivities() {
  const list = useActivities();
  const remove = useRemoveActivity();
  const confirm = useConfirmFlow<AdminActivity>(
    (a) => ({
      title: `Remove this ${ACTIVITY_LABELS[a.type].toLowerCase()}?`,
      description: `${a.user.name}’s ${oneDecimal(a.distanceKm)} km ${ACTIVITY_LABELS[a.type].toLowerCase()} and its route are deleted and drop out of every total. This can’t be undone.`,
    }),
    remove,
  );
  return (
    <Card lift className="overflow-hidden">
      <CardHeader
        title="Recent activities"
        description="Newest first. Remove one only if it is clearly fake, for example a 300 km/h “run”."
        className="pb-4"
      />
      <ListBody
        list={list}
        noun="activities"
        empty={{ icon: Activity, title: 'No activities yet', description: 'Walks, runs and rides riders track with Pulse appear here.' }}
      >
        <Table>
          <THead>
            <tr>
              <TH>Rider</TH>
              <TH>Type</TH>
              <TH className="hidden md:table-cell">Started</TH>
              <TH className="text-right">Distance</TH>
              <TH className="hidden text-right sm:table-cell">Time</TH>
              <TH className="hidden text-right lg:table-cell">Avg speed</TH>
              <TH className="hidden text-right lg:table-cell">Climb</TH>
              <TH className="w-12">
                <span className="sr-only">Actions</span>
              </TH>
            </tr>
          </THead>
          <tbody>
            {list.items.map((a) => {
              const Icon = TYPE_ICONS[a.type];
              return (
                <TR key={a.id}>
                  <TD className="min-w-44">
                    <Link href={`/users/${a.user.id}`} className="hover:underline">
                      <UserCell name={a.user.name} avatarUrl={a.user.avatarUrl} size={28} />
                    </Link>
                  </TD>
                  <TD>
                    <div className="flex flex-wrap items-center gap-1.5">
                      <Badge tone="primary">
                        <Icon /> {ACTIVITY_LABELS[a.type]}
                      </Badge>
                      {a.looksWrong && <Badge tone="danger">Looks wrong</Badge>}
                    </div>
                  </TD>
                  <TD className="hidden whitespace-nowrap text-muted md:table-cell">{formatDateTime(a.startTime)}</TD>
                  <TD className="tabular text-right whitespace-nowrap">{oneDecimal(a.distanceKm)} km</TD>
                  <TD className="tabular hidden text-right whitespace-nowrap sm:table-cell">{formatSeconds(a.durationSec)}</TD>
                  <TD className={cn('tabular hidden text-right whitespace-nowrap lg:table-cell', a.looksWrong && 'font-semibold text-danger-ink')}>
                    {oneDecimal(a.avgSpeedKmh)} km/h
                  </TD>
                  <TD className="tabular hidden text-right whitespace-nowrap lg:table-cell">{km(a.elevationGainM)} m</TD>
                  <TD className="text-right">
                    <Button
                      variant="danger-ghost"
                      size="icon-sm"
                      onClick={() => confirm.ask(a)}
                      aria-label={`Remove activity by ${a.user.name}`}
                    >
                      <Trash2 />
                    </Button>
                  </TD>
                </TR>
              );
            })}
          </tbody>
        </Table>
      </ListBody>
      {confirm.dialog}
    </Card>
  );
}

export function PulseScreen() {
  const { data } = usePulseInsights();
  return (
    <>
      <PageHeader
        title="Pulse insights"
        description="How riders use Pulse to track walks, runs and rides on their own. Totals only: routes and live locations stay private to each rider."
      >
        <HeroStats
          stats={[
            { label: 'Activities tracked', value: data && formatNumber(data.totals.activities) },
            { label: 'Total distance', value: data && `${km(data.totals.distanceKm)} km` },
            { label: 'Riders using Pulse', value: data && formatNumber(data.totals.riders) },
          ]}
        />
      </PageHeader>
      <div className="flex flex-col gap-4">
        <ThisWeek data={data} />
        <div className="grid gap-4 lg:grid-cols-2">
          <ByType data={data} />
          <Leaders data={data} />
        </div>
        <RecentActivities />
      </div>
    </>
  );
}
