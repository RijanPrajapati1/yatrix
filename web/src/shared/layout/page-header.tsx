import { cn } from '@/shared/lib/cn';

/**
 * The teal page header, matching the app bar in the mobile app. The block
 * rendered right after it (usually a card) tucks into its lower edge.
 */
export function PageHeader({
  title,
  description,
  actions,
  children,
  className,
}: {
  title: string;
  description?: React.ReactNode;
  actions?: React.ReactNode;
  /** Extra content under the description, such as quick links. */
  children?: React.ReactNode;
  className?: string;
}) {
  return (
    <div
      className={cn(
        'page-hero -mb-10 flex flex-wrap items-start justify-between gap-4 rounded-[20px] px-5 pt-6 pb-16 sm:rounded-3xl sm:px-8 sm:pt-[30px] sm:pb-[74px]',
        className,
      )}
    >
      <div className="min-w-0">
        <h1 className="text-2xl leading-tight font-extrabold tracking-tight sm:text-[28px]">{title}</h1>
        {description && <p className="mt-1 max-w-[720px] text-sm text-white/85">{description}</p>}
        {children}
      </div>
      {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
    </div>
  );
}

/** Big numbers on the teal header (`children` of PageHeader). */
export function HeroStats({ stats }: { stats: { label: string; value: React.ReactNode }[] }) {
  return (
    <dl className="mt-[18px] flex flex-wrap gap-x-7 gap-y-3">
      {stats.map((s) => (
        <div key={s.label} className="flex flex-col-reverse">
          <dt className="text-xs text-white/78">{s.label}</dt>
          <dd className="tabular text-[22px] leading-tight font-extrabold tracking-tight text-white">{s.value ?? '—'}</dd>
        </div>
      ))}
    </dl>
  );
}
