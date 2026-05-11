/**
 * FCM Production Demo — Cloud Functions entry point.
 *
 * Exports:
 *  - sendToUser           callable    — fan-out to all of a user's devices
 *  - sendToTopic          callable    — broadcast to a topic
 *  - onNotificationCreated firestore  — write a doc → auto-send to its target
 *  - cleanupInvalidTokens scheduled   — periodically purge stale tokens
 *
 * All functions use the FCM HTTP v1 API (via firebase-admin), NOT the
 * deprecated legacy server key API. The legacy API was shut down June 20, 2024.
 */

import * as admin from "firebase-admin";

admin.initializeApp();

export {sendToUser, sendToTopic, clearUnreadCount} from "./callable";
export {onNotificationCreated} from "./triggers";
export {cleanupInvalidTokens} from "./scheduled";
