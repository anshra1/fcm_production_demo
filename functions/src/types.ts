/**
 * Wire format for notification requests. All callable functions and the
 * Firestore-triggered function consume this same shape, so the client
 * has one mental model regardless of how the send is initiated.
 */

export type PayloadType = "plain" | "image" | "silent" | "actions";

export interface NotificationPayload {
  title: string;
  body: string;
  /** Deep-link route, e.g. "/messages/abc123". Stored in data.route. */
  route?: string;
  /** Public HTTPS image URL (Android: BigPicture; iOS: rich attachment). */
  imageUrl?: string;
  /** Free-form key/value pairs. Merged into the FCM `data` block. */
  data?: Record<string, string>;
  /** Notification kind — drives client-side rendering choices. */
  type?: PayloadType;
  /** "high" wakes the device; "normal" batches with other traffic. */
  priority?: "high" | "normal";
  /** Server-assigned id used for idempotency (dedupe duplicate deliveries). */
  messageId?: string;
  /**
   * Unread badge count to display on the launcher icon (iOS).
   * The server should compute this from the user's unread state and pass it
   * here. Pass 0 to clear the badge. Android badges are auto-managed by the
   * launcher when grouping is enabled.
   */
  badge?: number;
  /** Thread/group key for stacking related notifications together. */
  threadId?: string;
}

export interface SendToUserRequest {
  userId: string;
  payload: NotificationPayload;
}

export interface SendToTopicRequest {
  topic: string;
  payload: NotificationPayload;
}

export interface SendResult {
  successCount: number;
  failureCount: number;
  invalidTokensRemoved: number;
}
