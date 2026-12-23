/** A rider group (`GET /superadmin/groups`). */
export interface Group {
  id: string;
  name: string;
  description: string;
  coverImageUrl: string | null;
  memberCount: number;
  organizerId: string;
  organizerName: string;
  lastMessageAt: string | null;
  createdAt: string;
}

export interface GroupMember {
  userId: string;
  name: string;
  avatarUrl: string;
  role: 'owner' | 'member';
  joinedAt: string;
}

/** A group chat message as the superadmin sees it. */
export interface AdminGroupMessage {
  id: string;
  groupId: string;
  senderId: string;
  senderName: string;
  senderAvatarUrl: string;
  text: string;
  sentAt: string;
  openReports: number;
}
