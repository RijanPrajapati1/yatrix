'use client';

import { useState } from 'react';
import Link from 'next/link';
import {
  Bike,
  CalendarClock,
  Flag,
  Hourglass,
  MapPin,
  MessageSquareText,
  Newspaper,
  UsersRound,
  UserRoundPlus,
} from 'lucide-react';
import { Button } from '@/shared/ui/button';
import { PageHeader } from '@/shared/layout/page-header';
import { formatNumber } from '@/shared/lib/format';
import { RecentFeedbackPreview } from '@/features/feedback';
import { useReportsSummary } from '@/features/reports';
import { TopRidersPreview } from '@/features/top-users';
import { useAnalytics, useStats } from '../application/use-overview';
import type { AnalyticsWindow } from '../domain/analytics';
import { ActiveUsersCard } from './active-users-card';
import { ActivityChart } from './activity-chart';
import { BreakdownCard } from './breakdown-card';
import { KpiCard } from './kpi-card';
import { RatingCard } from './rating-card';

const STATUS_COLORS: Record<string, string> = {
  pending: 'var(--warning)',
  approved: 'var(--success)',
  declined: 'var(--danger)',
  open: 'var(--accent)',
  inProgress: 'var(--warning)',
  resolved: 'var(--success)',
};

/** Quick links in the header to queues that are waiting on the team. */
function NeedsAttention({
  openReports,
  openFeedback,
  pendingRequests,
}: {
  openReports?: number;
  openFeedback?: number;
  pendingRequests?: number;
}) {
  const links = [
    openReports
      ? { href: '/reports', icon: Flag, label: `${formatNumber(openReports)} open report${openReports === 1 ? '' : 's'}` }
      : null,
    openFeedback ? { href: '/feedback', icon: MessageSquareText, label: `${formatNumber(openFeedback)} open feedback` } : null,
    pendingRequests
      ? {
          href: '/content/requests',
          icon: Hourglass,
          label: `${formatNumber(pendingRequests)} pending request${pendingRequests === 1 ? '' : 's'}`,
        }
      : null,
  ].filter((l) => l !== null);
  if (links.length === 0) return null;
  return (
    <div className="mt-4 flex flex-wrap items-center gap-2">
      <span className="mr-1 text-xs font-semibold text-white/80">Needs attention</span>
      {links.map(({ href, icon: Icon, label }) => (
        <Button key={href} asChild variant="secondary" size="sm">
          <Link href={href}>
            <Icon /> {label}
          </Link>
        </Button>
      ))}
    </div>
  );
}

export function OverviewScreen() {
  const [days, setDays] = useState<AnalyticsWindow>(30);
  const stats = useStats();
  const analytics = useAnalytics(days);
  const reports = useReportsSummary();
  const s = stats.data;
  const a = analytics.data;
  const openFeedback = a ? (a.feedbackByStatus.find((r) => r.key === 'open')?.count ?? 0) : undefined;
  const loadingStats = stats.isPending;
  const loadingAnalytics = analytics.isPending;

  return (
    <>
      <PageHeader title="Overview" description="How the Yatrix community is doing right now.">
        <NeedsAttention openReports={reports.data?.counts.open} openFeedback={openFeedback} pendingRequests={s?.pendingRequests} />
      </PageHeader>

      <section aria-label="Key numbers" className="grid grid-cols-2 gap-3 sm:gap-4 md:grid-cols-3 xl:grid-cols-4">
        <KpiCard
          label="Riders"
          icon={UsersRound}
          value={s?.riders}
          loading={loadingStats}
          hint={
            s && (
              <>
                {s.newRidersLast7Days > 0 ? (
                  <span className="text-success-ink">+{formatNumber(s.newRidersLast7Days)} this week</span>
                ) : (
                  'No new riders this week'
                )}
                {s.disabledUsers > 0 && <span className="text-danger-ink"> · {formatNumber(s.disabledUsers)} disabled</span>}
              </>
            )
          }
        />
        <KpiCard label="Rides" icon={Bike} value={s?.rides} loading={loadingStats} tone="info" hint={s && `${formatNumber(s.superadmins)} superadmin${s.superadmins === 1 ? '' : 's'} on the team`} />
        <KpiCard label="Upcoming rides" icon={CalendarClock} value={s?.upcomingRides} loading={loadingStats} tone="info" hint="Scheduled to start later" />
        <KpiCard
          label="Pending requests"
          icon={Hourglass}
          value={s?.pendingRequests}
          loading={loadingStats}
          tone={s && s.pendingRequests > 0 ? 'warning' : 'neutral'}
          hint="Waiting for an organizer"
        />
        <KpiCard label="Posts" icon={Newspaper} value={s?.posts} loading={loadingStats} tone="accent" hint={s && `${formatNumber(s.comments)} comments`} />
        <KpiCard label="Places" icon={MapPin} value={s?.places} loading={loadingStats} hint="Shared by riders" />
        <KpiCard label="Groups" icon={UserRoundPlus} value={s?.groups} loading={loadingStats} tone="info" hint="Rider communities" />
        <KpiCard
          label="Open feedback"
          icon={MessageSquareText}
          value={openFeedback}
          loading={loadingAnalytics}
          tone={openFeedback ? 'accent' : 'neutral'}
          hint={openFeedback ? 'Needs a reply' : 'All caught up'}
        />
      </section>

      <section className="mt-4 grid gap-4 xl:grid-cols-3">
        <div className="xl:col-span-2">
          <ActivityChart data={a} loading={loadingAnalytics} days={days} onDaysChange={setDays} />
        </div>
        <div className="flex flex-col gap-4">
          <ActiveUsersCard data={a?.activeUsers} loading={loadingAnalytics} />
          <RatingCard average={a?.feedbackAverageRating} count={a?.feedbackRatings} loading={loadingAnalytics} />
        </div>
      </section>

      <section aria-label="Breakdowns" className="mt-4 grid gap-4 md:grid-cols-2 xl:grid-cols-3">
        <BreakdownCard
          title="Rides by category"
          description="All rides, all time"
          data={a?.ridesByCategory}
          loading={loadingAnalytics}
          order={['cycling', 'trekking', 'hiking', 'riding']}
          emptyText="No rides have been created yet."
        />
        <BreakdownCard
          title="Join requests by status"
          description="All requests, all time"
          data={a?.requestsByStatus}
          loading={loadingAnalytics}
          order={['pending', 'approved', 'declined']}
          colorFor={(k) => STATUS_COLORS[k] ?? 'var(--primary)'}
          emptyText="No one has asked to join a ride yet."
        />
        <BreakdownCard
          title="Feedback by status"
          description="All feedback, all time"
          data={a?.feedbackByStatus}
          loading={loadingAnalytics}
          order={['open', 'inProgress', 'resolved']}
          colorFor={(k) => STATUS_COLORS[k] ?? 'var(--primary)'}
          emptyText="No feedback has arrived yet."
        />
      </section>

      <section className="mt-4 grid gap-4 lg:grid-cols-2">
        <TopRidersPreview />
        <RecentFeedbackPreview />
      </section>
    </>
  );
}
