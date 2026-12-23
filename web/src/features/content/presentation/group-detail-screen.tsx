'use client';

import { useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { ArrowLeft, Crown, Flag, MessagesSquare, Pencil, Trash2, UserMinus, UsersRound } from 'lucide-react';
import { ApiError } from '@/core/http/errors';
import { Card, CardHeader } from '@/shared/ui/card';
import { Badge } from '@/shared/ui/badge';
import { Button } from '@/shared/ui/button';
import { Avatar } from '@/shared/ui/avatar';
import { Skeleton } from '@/shared/ui/skeleton';
import { PageHeader } from '@/shared/layout/page-header';
import { TableSkeleton } from '@/shared/components/data-table';
import { EmptyState, ErrorState, LoadMore } from '@/shared/components/states';
import { useConfirmFlow } from '@/shared/components/confirm-dialog';
import { formatDate, formatNumber, timeAgo } from '@/shared/lib/format';
import { contentRepository } from '../data/content.repository';
import {
  useGroup,
  useGroupMembers,
  useGroupMessages,
  useRemoveContent,
  useRemovePart,
} from '../application/use-content';
import type { AdminGroupMessage, Group, GroupMember } from '../domain/group';
import { EditContentDialog } from './edit-content-dialog';
import { GROUP_FIELDS } from './groups-screen';
import { Thumb } from './thumb';

function Messages({ group }: { group: Group }) {
  const list = useGroupMessages(group.id);
  const remove = useRemovePart(
    (m: AdminGroupMessage) => contentRepository.removeGroupMessage(group.id, m.id),
    'Message removed',
  );
  const confirm = useConfirmFlow<AdminGroupMessage>(
    (m) => ({
      title: `Remove this message by ${m.senderName}?`,
      description: m.openReports
        ? `It disappears from the group chat and its ${m.openReports} open report${m.openReports === 1 ? ' is' : 's are'} resolved.`
        : 'It disappears from the group chat for every member.',
    }),
    remove,
  );
  // Each page arrives oldest to newest, latest page first; show newest first.
  const items = [...list.items].sort((a, b) => b.sentAt.localeCompare(a.sentAt));

  return (
    <Card lift className="overflow-hidden">
      <CardHeader
        title="Recent messages"
        description={`The group chat that all ${formatNumber(group.memberCount)} members can read. Direct messages between riders are never shown here.`}
        className="pb-4"
      />
      {list.isLoading ? (
        <TableSkeleton rows={5} columns={2} />
      ) : list.isError ? (
        <ErrorState error={list.error} onRetry={() => void list.refetch()} />
      ) : items.length === 0 ? (
        <EmptyState compact icon={MessagesSquare} title="No messages yet" description="Nobody has written in this group." />
      ) : (
        <>
          <ul className="divide-y divide-border border-t border-border">
            {items.map((m) => (
              <li key={m.id} className="group flex items-start gap-3 px-5 py-3.5">
                <Avatar name={m.senderName} src={m.senderAvatarUrl} size={32} />
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
                    <Link href={`/users/${m.senderId}`} className="truncate text-sm font-semibold hover:underline">
                      {m.senderName}
                    </Link>
                    {m.openReports > 0 && (
                      <Link href="/reports">
                        <Badge tone="danger">
                          <Flag /> Reported {m.openReports}×
                        </Badge>
                      </Link>
                    )}
                    <span className="text-xs text-subtle">{timeAgo(m.sentAt)}</span>
                  </div>
                  <p className="mt-1 text-sm leading-relaxed break-words whitespace-pre-line text-muted">{m.text}</p>
                </div>
                <Button
                  variant="danger-ghost"
                  size="icon-sm"
                  onClick={() => confirm.ask(m)}
                  aria-label={`Remove message by ${m.senderName}`}
                >
                  <Trash2 />
                </Button>
              </li>
            ))}
          </ul>
          <LoadMore
            count={items.length}
            hasMore={list.hasMore}
            loading={list.isLoadingMore}
            onClick={list.loadMore}
            noun="latest messages"
          />
        </>
      )}
      {confirm.dialog}
    </Card>
  );
}

function Members({ group }: { group: Group }) {
  const list = useGroupMembers(group.id);
  const remove = useRemovePart(
    (u: GroupMember) => contentRepository.removeGroupMember(group.id, u.userId),
    'Member removed',
  );
  const confirm = useConfirmFlow<GroupMember>(
    (u) => ({
      title: `Remove ${u.name} from ${group.name}?`,
      description: 'They leave the group and its chat. They can join again unless you disable their account.',
    }),
    remove,
  );
  return (
    <Card lift className="overflow-hidden">
      <CardHeader title="Members" description={`${formatNumber(group.memberCount)} riders`} className="pb-4" />
      {list.isLoading ? (
        <TableSkeleton rows={5} columns={1} />
      ) : list.isError ? (
        <ErrorState error={list.error} onRetry={() => void list.refetch()} />
      ) : list.items.length === 0 ? (
        <EmptyState compact icon={UsersRound} title="No members" />
      ) : (
        <>
          <ul className="divide-y divide-border border-t border-border">
            {list.items.map((u) => (
              <li key={u.userId} className="flex items-center gap-3 px-5 py-2.5">
                <Link href={`/users/${u.userId}`} className="group flex min-w-0 flex-1 items-center gap-3">
                  <Avatar name={u.name} src={u.avatarUrl} size={32} />
                  <div className="min-w-0">
                    <div className="truncate text-sm font-medium group-hover:underline">{u.name}</div>
                    <div className="text-xs text-muted">Joined {formatDate(u.joinedAt)}</div>
                  </div>
                </Link>
                {u.role === 'owner' ? (
                  <Badge tone="accent">
                    <Crown /> Owner
                  </Badge>
                ) : (
                  <Button
                    variant="danger-ghost"
                    size="icon-sm"
                    onClick={() => confirm.ask(u)}
                    aria-label={`Remove ${u.name} from the group`}
                  >
                    <UserMinus />
                  </Button>
                )}
              </li>
            ))}
          </ul>
          <LoadMore
            count={list.items.length}
            hasMore={list.hasMore}
            loading={list.isLoadingMore}
            onClick={list.loadMore}
            noun="members"
          />
        </>
      )}
      {confirm.dialog}
    </Card>
  );
}

export function GroupDetailScreen({ id }: { id: string }) {
  const router = useRouter();
  const query = useGroup(id);
  const [editing, setEditing] = useState(false);
  const removeGroup = useRemoveContent('group');
  const confirmRemove = useConfirmFlow<Group>(
    (g) => ({
      title: `Remove “${g.name}”?`,
      description: `The group, its ${formatNumber(g.memberCount)} memberships and its whole chat history will be deleted. This can’t be undone.`,
    }),
    {
      mutate: (g, options) =>
        removeGroup.mutate(g.id, {
          onSuccess: () => {
            options.onSuccess();
            router.replace('/content/groups');
          },
        }),
      isPending: removeGroup.isPending,
    },
  );
  const g = query.data;

  return (
    <>
      <Link
        href="/content/groups"
        className="mb-4 inline-flex items-center gap-1.5 text-sm font-medium text-muted hover:text-foreground"
      >
        <ArrowLeft className="size-4" /> Groups
      </Link>
      {query.isPending ? (
        <div className="flex flex-col gap-4">
          <Skeleton className="h-44 rounded-3xl" />
          <Skeleton className="h-72 rounded-[18px]" />
        </div>
      ) : query.isError ? (
        <Card>
          {query.error instanceof ApiError && query.error.status === 404 ? (
            <EmptyState icon={UsersRound} title="Group not found" description="It may have been removed." />
          ) : (
            <ErrorState error={query.error} onRetry={() => void query.refetch()} />
          )}
        </Card>
      ) : (
        g && (
          <>
            <PageHeader
              title={g.name}
              description={
                <>
                  {g.description && <>{g.description} </>}
                  Owned by{' '}
                  <Link href={`/users/${g.organizerId}`} className="font-semibold text-white hover:underline">
                    {g.organizerName}
                  </Link>{' '}
                  · created {formatDate(g.createdAt)}
                </>
              }
              actions={
                <>
                  <Button variant="secondary" onClick={() => setEditing(true)}>
                    <Pencil /> Edit group
                  </Button>
                  <Button variant="secondary" onClick={() => confirmRemove.ask(g)}>
                    <Trash2 /> Remove group
                  </Button>
                </>
              }
            >
              {g.coverImageUrl && (
                <Thumb src={g.coverImageUrl} className="mt-4 h-20 w-36 rounded-xl ring-2 ring-white/30" fallback={UsersRound} />
              )}
            </PageHeader>
            <div className="grid items-start gap-4 xl:grid-cols-[minmax(0,1.3fr)_minmax(0,1fr)]">
              <Messages group={g} />
              <Members group={g} />
            </div>
            <EditContentDialog
              kind="group"
              item={editing ? g : null}
              title={`Edit “${g.name}”`}
              fields={GROUP_FIELDS}
              onClose={() => setEditing(false)}
            />
          </>
        )
      )}
      {confirmRemove.dialog}
    </>
  );
}
