import * as admin from "firebase-admin";
import {onCall, HttpsError} from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";

import {buildMessage} from "./payload_builder";
import {cleanupFromBatchResponse} from "./token_cleanup";
import {SendResult, SendToTopicRequest, SendToUserRequest} from "./types";
import {bumpUnreadCount, resetUnreadCount} from "./unread_counter";

/**
 * sendToUser
 *
 * Looks up every active token for `userId` in Firestore, then fans out
 * the same payload to all of them via sendEachForMulticast.
 *
 * Why sendEachForMulticast (not sendMulticast):
 *   - sendMulticast is deprecated as of firebase-admin 12+
 *   - sendEachForMulticast returns per-token error info → cleanup possible
 *   - 500 token batch limit per call, paginate if needed
 */
export const sendToUser = onCall<SendToUserRequest>(
  {region: "us-central1", maxInstances: 10},
  async (request): Promise<SendResult> => {
    // In a real app you'd check request.auth?.uid against an admin claim or
    // verify the caller is allowed to send to this user. For the demo we
    // require any authenticated caller.
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign-in required.");
    }
    const {userId, payload} = request.data;
    if (!userId || !payload?.title) {
      throw new HttpsError("invalid-argument", "userId and payload.title required.");
    }

    const tokens = await fetchActiveTokens(userId);
    if (tokens.length === 0) {
      logger.warn(`No active tokens for user ${userId}`);
      return {successCount: 0, failureCount: 0, invalidTokensRemoved: 0};
    }

    // Increment unread BEFORE building the payload so the badge in the
    // outgoing message reflects the post-send count. Caller-supplied badge
    // (if any) is overridden — server is the source of truth.
    if (payload.type !== "silent") {
      payload.badge = await bumpUnreadCount(userId);
    }

    const baseMessage = buildMessage(payload);
    const response = await admin.messaging().sendEachForMulticast({
      ...baseMessage,
      tokens,
    });

    const removed = await cleanupFromBatchResponse(tokens, response);

    logger.info("sendToUser complete", {
      userId,
      tokenCount: tokens.length,
      successCount: response.successCount,
      failureCount: response.failureCount,
      removed,
    });

    return {
      successCount: response.successCount,
      failureCount: response.failureCount,
      invalidTokensRemoved: removed,
    };
  },
);

/**
 * sendToTopic
 *
 * Topics let the server broadcast without storing per-device tokens.
 * Drawback: no per-recipient error reporting, no token cleanup possible.
 * Best for: news, marketing, anything where exact delivery doesn't matter.
 */
export const sendToTopic = onCall<SendToTopicRequest>(
  {region: "us-central1"},
  async (request): Promise<{messageId: string}> => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign-in required.");
    }
    const {topic, payload} = request.data;
    if (!topic || !payload?.title) {
      throw new HttpsError("invalid-argument", "topic and payload.title required.");
    }

    const baseMessage = buildMessage(payload);
    const messageId = await admin.messaging().send({
      ...baseMessage,
      topic,
    });

    logger.info("sendToTopic complete", {topic, messageId});
    return {messageId};
  },
);

/**
 * clearUnreadCount
 *
 * Resets the server-side unread counter for the calling user, and pushes a
 * silent FCM message with badge=0 so iOS updates the launcher immediately
 * (without it, the badge won't change until the next visible notification).
 *
 * Auth check: caller can only clear THEIR OWN counter. We trust the JWT;
 * never accept a userId from the client request body.
 */
export const clearUnreadCount = onCall(
  {region: "us-central1"},
  async (request): Promise<{cleared: boolean}> => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign-in required.");
    }
    const userId = request.auth.uid;

    await resetUnreadCount(userId);

    // Silent badge-clear push. apns.badge=0 removes the dot on iOS.
    // Android badges are auto-cleared when the user opens the app, so this
    // is iOS-targeted (but harmless on Android).
    const tokens = await fetchActiveTokens(userId);
    if (tokens.length > 0) {
      try {
        await admin.messaging().sendEachForMulticast({
          tokens,
          data: {type: "silent", badge: "0"},
          apns: {
            headers: {"apns-priority": "5"},
            payload: {aps: {"content-available": 1, badge: 0}},
          },
          android: {priority: "normal"},
        });
      } catch (e) {
        logger.warn("Badge-clear push failed (non-fatal)", e);
      }
    }
    return {cleared: true};
  },
);

async function fetchActiveTokens(userId: string): Promise<string[]> {
  const snapshot = await admin
    .firestore()
    .collection("device_tokens")
    .where("userId", "==", userId)
    .where("active", "==", true)
    .get();

  // Dedupe — same physical device can register more than once during dev.
  const tokens = new Set<string>();
  snapshot.forEach((doc) => {
    const t = doc.get("token");
    if (typeof t === "string" && t.length > 0) tokens.add(t);
  });
  return Array.from(tokens);
}
