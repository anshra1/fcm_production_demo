import * as admin from "firebase-admin";
import {onDocumentCreated} from "firebase-functions/v2/firestore";
import * as logger from "firebase-functions/logger";

import {buildMessage} from "./payload_builder";
import {cleanupFromBatchResponse} from "./token_cleanup";
import {NotificationPayload} from "./types";
import {bumpUnreadCount} from "./unread_counter";

/**
 * Firestore trigger: when a new doc lands in /notifications/{id}, send it.
 *
 * This is the pattern most production apps converge on because:
 *  - Admin tools, analytics jobs, and other services can just write a doc.
 *  - You get audit history for free (the doc IS the audit trail).
 *  - Retries are easier — re-write the doc, function fires again.
 *  - No client SDK needed; works from any backend that can talk to Firestore.
 *
 * Doc schema:
 * {
 *   target: { type: "user" | "topic", value: "userIdOrTopicName" },
 *   payload: NotificationPayload,
 *   status: "pending" | "sent" | "failed",   // mutated by this function
 *   createdAt: <serverTimestamp>,
 *   sentAt?: <serverTimestamp>,
 *   result?: { successCount, failureCount }
 * }
 */
export const onNotificationCreated = onDocumentCreated(
  {document: "notifications/{notifId}", region: "us-central1"},
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const data = snap.data();
    const target = data.target as {type: "user" | "topic"; value: string};
    const payload = data.payload as NotificationPayload;

    if (!target?.value || !payload?.title) {
      await snap.ref.update({
        status: "failed",
        error: "Missing target or payload.title",
      });
      return;
    }

    // Stamp the FCM messageId into the payload so duplicate deliveries
    // (which DO happen — FCM is at-least-once) can be deduped client-side.
    payload.messageId = event.params.notifId;

    try {
      if (target.type === "topic") {
        await sendTopic(target.value, payload);
        await snap.ref.update({
          status: "sent",
          sentAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      } else {
        const result = await sendUser(target.value, payload);
        await snap.ref.update({
          status: "sent",
          sentAt: admin.firestore.FieldValue.serverTimestamp(),
          result,
        });
      }
    } catch (err) {
      logger.error("Notification trigger failed", err);
      await snap.ref.update({
        status: "failed",
        error: (err as Error).message,
      });
    }
  },
);

async function sendUser(
  userId: string,
  payload: NotificationPayload,
): Promise<{successCount: number; failureCount: number}> {
  const snapshot = await admin
    .firestore()
    .collection("device_tokens")
    .where("userId", "==", userId)
    .where("active", "==", true)
    .get();

  const tokens = snapshot.docs
    .map((d) => d.get("token") as string)
    .filter((t) => typeof t === "string" && t.length > 0);

  if (tokens.length === 0) {
    return {successCount: 0, failureCount: 0};
  }

  // Server is authoritative for the badge — increment + override.
  if (payload.type !== "silent") {
    payload.badge = await bumpUnreadCount(userId);
  }

  const message = buildMessage(payload);
  const response = await admin.messaging().sendEachForMulticast({
    ...message,
    tokens,
  });
  await cleanupFromBatchResponse(tokens, response);
  return {
    successCount: response.successCount,
    failureCount: response.failureCount,
  };
}

async function sendTopic(
  topic: string,
  payload: NotificationPayload,
): Promise<void> {
  const message = buildMessage(payload);
  await admin.messaging().send({...message, topic});
}
