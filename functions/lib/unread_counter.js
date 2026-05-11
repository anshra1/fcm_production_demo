"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.bumpUnreadCount = bumpUnreadCount;
exports.resetUnreadCount = resetUnreadCount;
const admin = __importStar(require("firebase-admin"));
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
async function bumpUnreadCount(userId) {
    const ref = admin.firestore().collection(COLLECTION).doc(userId);
    return admin.firestore().runTransaction(async (tx) => {
        const snap = await tx.get(ref);
        const current = snap.data()?.count ?? 0;
        const next = current + 1;
        tx.set(ref, {
            count: next,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        return next;
    });
}
/**
 * Resets the counter to zero. Called by clearUnreadCount callable when the
 * user opens the inbox. Silent — does not push.
 */
async function resetUnreadCount(userId) {
    await admin.firestore().collection(COLLECTION).doc(userId).set({
        count: 0,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
}
//# sourceMappingURL=unread_counter.js.map