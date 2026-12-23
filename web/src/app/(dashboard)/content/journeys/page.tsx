import type { Metadata } from 'next';
import { JourneysScreen } from '@/features/content';

export const metadata: Metadata = { title: 'Journeys' };

export default function Page() {
  return <JourneysScreen />;
}
