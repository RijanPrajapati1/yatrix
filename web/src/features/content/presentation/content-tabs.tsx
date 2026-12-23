'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { Bike, Hourglass, MapPin, MessageCircle, MessageSquareText, Newspaper, Route, UsersRound } from 'lucide-react';
import { PageHeader } from '@/shared/layout/page-header';
import { Card } from '@/shared/ui/card';
import { cn } from '@/shared/lib/cn';

const TABS = [
  { href: '/content/posts', label: 'Posts', icon: Newspaper },
  { href: '/content/comments', label: 'Comments', icon: MessageCircle },
  { href: '/content/rides', label: 'Rides', icon: Bike },
  { href: '/content/requests', label: 'Join requests', icon: Hourglass },
  { href: '/content/places', label: 'Places', icon: MapPin },
  { href: '/content/reviews', label: 'Reviews', icon: MessageSquareText },
  { href: '/content/groups', label: 'Groups', icon: UsersRound },
  { href: '/content/journeys', label: 'Journeys', icon: Route },
];

export function ContentTabs() {
  const pathname = usePathname();
  return (
    <nav aria-label="Content type" className="overflow-x-auto border-b border-border px-3">
      <div className="flex min-w-max gap-1">
        {TABS.map((t) => {
          const active = pathname === t.href || pathname.startsWith(`${t.href}/`);
          const Icon = t.icon;
          return (
            <Link
              key={t.href}
              href={t.href}
              aria-current={active ? 'page' : undefined}
              className={cn(
                '-mb-px inline-flex h-10 items-center gap-2 border-b-2 px-3 text-sm font-medium transition-colors',
                active ? 'border-primary text-foreground' : 'border-transparent text-muted hover:text-foreground',
              )}
            >
              <Icon className={cn('size-4', active ? 'text-primary-ink' : 'text-subtle')} />
              {t.label}
            </Link>
          );
        })}
      </div>
    </nav>
  );
}

export function ContentHeader() {
  return (
    <PageHeader
      title="Content"
      description="Everything riders have shared. Edit or remove anything that breaks the community guidelines."
    />
  );
}

/**
 * The content section's frame: header, then a card holding the tabs and the
 * list. Detail pages (a single group) bring their own header instead.
 */
export function ContentFrame({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  if (/^\/content\/groups\/[^/]+/.test(pathname)) return children;
  return (
    <>
      <ContentHeader />
      <Card lift className="overflow-hidden">
        <ContentTabs />
        {children}
      </Card>
    </>
  );
}
