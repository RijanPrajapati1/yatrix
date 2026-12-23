import type { Metadata } from 'next';
import { PulseScreen } from '@/features/pulse';

export const metadata: Metadata = { title: 'Pulse insights' };

export default function Page() {
  return <PulseScreen />;
}
