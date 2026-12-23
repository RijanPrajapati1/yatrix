import type { Metadata } from 'next';
import { GroupDetailScreen } from '@/features/content';

export const metadata: Metadata = { title: 'Group' };

export default async function Page({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  return <GroupDetailScreen id={id} />;
}
