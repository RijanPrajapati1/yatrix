import { cn } from '@/shared/lib/cn';

export function Card({
  className,
  lift,
  ...props
}: React.HTMLAttributes<HTMLDivElement> & {
  /** A deeper shadow, for the card that tucks into the page header. */
  lift?: boolean;
}) {
  return (
    <div
      className={cn(
        'min-w-0 rounded-[18px] border border-border/70 bg-surface',
        lift ? 'shadow-lift' : 'shadow-card',
        className,
      )}
      {...props}
    />
  );
}

/** A row of filters along the top of a card, above its list or table. */
export function CardToolbar({ className, ...props }: React.HTMLAttributes<HTMLDivElement>) {
  return <div className={cn('flex flex-wrap items-center gap-3 border-b border-border px-4 py-3.5', className)} {...props} />;
}

export function CardHeader({
  title,
  description,
  action,
  className,
}: {
  title: React.ReactNode;
  description?: React.ReactNode;
  action?: React.ReactNode;
  className?: string;
}) {
  return (
    <div className={cn('flex flex-wrap items-start justify-between gap-3 px-5 pt-5', className)}>
      <div className="min-w-0">
        <h2 className="text-[15px] font-bold text-foreground">{title}</h2>
        {description && <p className="mt-0.5 text-[13px] text-muted">{description}</p>}
      </div>
      {action}
    </div>
  );
}
