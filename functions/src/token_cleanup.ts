import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";

/**
 * Errors that mean "this token will NEVER work again — delete it":
 *  - registration-token-not-registered:
 *      User uninstalled, cleared data, or token was rotated.
 *  - invalid-registration-token / invalid-argument (when on token field):
 *      Malformed; client bug.
 *
 * Errors that are TRANSIENT and should be retried, NOT cleaned up:
 *  - unavailable, internal, quota-exceeded, deadline-exceeded
 */
const FATAL_TOKEN_ERRORS = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
]);

/**
 * Inspects a multicast/batch response and deletes any tokens that came back
 * with a fatal error. Returns the count of tokens removed.
 *
 * Production note: we mark tokens `active: false` rather than deleting the
 * doc — this preserves audit history and allows analytics on churn rate.
 */
export async function cleanupFromBatchResponse(
  tokens: string[],
  response: admin.messaging.BatchResponse,
): Promise<number> {
  const toDeactivate: string[] = [];

  response.responses.forEach((resp, idx) => {
    if (resp.success) return;
    const code = resp.error?.code ?? "";
    if (FATAL_TOKEN_ERRORS.has(code)) {
      toDeactivate.push(tokens[idx]);
    } else if (resp.error) {
      logger.warn("Transient FCM error (will retry on next send)", {
        code,
        message: resp.error.message,
      });
    }
  });

  if (toDeactivate.length === 0) return 0;

  const db = admin.firestore();
  const batch = db.batch();
  // Token doc IDs in our schema: ${userId}_${hashCode}. We don't know
  // userId here, so we query by token field instead.
  const snapshot = await db
    .collection("device_tokens")
    .where("token", "in", toDeactivate.slice(0, 30)) // Firestore "in" caps at 30
    .get();

  snapshot.forEach((doc) => {
    batch.update(doc.ref, {
      active: false,
      deactivatedAt: admin.firestore.FieldValue.serverTimestamp(),
      deactivationReason: "fcm_unregistered",
    });
  });

  await batch.commit();
  logger.info(`Deactivated ${snapshot.size} stale tokens`);
  return snapshot.size;
}
