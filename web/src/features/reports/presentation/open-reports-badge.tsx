'use client';

import { useReportsSummary } from '../application/use-reports';

/** Sidebar badge with the number of items waiting in the reports queue. */
export function OpenReportsBadge() {
  const { data } = useReportsSummary();
  const open = data?.counts.open;
  if (!open) return null;
  return (
    <span className="tabular rounded-full bg-accent px-1.5 text-[11px] leading-5 font-semibold text-white group-aria-[current=page]:bg-white group-aria-[current=page]:text-accent-ink">
      {open > 99 ? '99+' : open}
    </span>
  );
}
