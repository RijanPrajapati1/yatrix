import { ContentHeader, ContentTabs } from '@/features/content';
import { Card } from '@/shared/ui/card';

export default function ContentLayout({ children }: { children: React.ReactNode }) {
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
