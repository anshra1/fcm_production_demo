import * as admin from "firebase-admin";

const COLLECTION = "user_unread_counts";

/**
 * Atomically increments the user's unread counter and returns the NEW value.
 *
 * Why a transaction (vs FieldValue.increment + read-back):
 *   - increment() returns the merge result asynchronously; we'd need a
 *     follow-up read to get the post-write value. That's two round-trips.
 *   - The transaction does it in one and is also race-safe against a
 *     simultaneous clearUnread call.
 *
 * Returns 1 if the user has no prior count (first-ever notification).
 */
export async function bumpUnreadCount(userId: string): Promise<number> {
  const ref = admin.firestore().collection(COLLECTION).doc(userId);
  return admin.firestore().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const current = (snap.data()?.count as number | undefined) ?? 0;
    const next = current + 1;
    tx.set(
      ref,
      {
        count: next,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      {merge: true},
    );
    return next;
  });
}

/**
 * Resets the counter to zero. Called by clearUnreadCount callable when the
 * user opens the inbox. Silent — does not push.
 */
export async function resetUnreadCount(userId: string): Promise<void> {
  await admin.firestore().collection(COLLECTION).doc(userId).set(
    {
      count: 0,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    {merge: true},
  );
}
