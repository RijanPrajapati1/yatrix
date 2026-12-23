import { ContentFrame } from '@/features/content';

export default function ContentLayout({ children }: { children: React.ReactNode }) {
  return <ContentFrame>{children}</ContentFrame>;
}
