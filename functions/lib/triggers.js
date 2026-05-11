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
exports.onNotificationCreated = void 0;
const admin = __importStar(require("firebase-admin"));
const firestore_1 = require("firebase-functions/v2/firestore");
const logger = __importStar(require("firebase-functions/logger"));
const payload_builder_1 = require("./payload_builder");
const token_cleanup_1 = require("./token_cleanup");
const unread_counter_1 = require("./unread_counter");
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
exports.onNotificationCreated = (0, firestore_1.onDocumentCreated)({ document: "notifications/{notifId}", region: "us-central1" }, async (event) => {
    const snap = event.data;
    if (!snap)
        return;
    const data = snap.data();
    const target = data.target;
    const payload = data.payload;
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
        }
        else {
            const result = await sendUser(target.value, payload);
            await snap.ref.update({
                status: "sent",
                sentAt: admin.firestore.FieldValue.serverTimestamp(),
                result,
            });
        }
    }
    catch (err) {
        logger.error("Notification trigger failed", err);
        await snap.ref.update({
            status: "failed",
            error: err.message,
        });
    }
});
async function sendUser(userId, payload) {
    const snapshot = await admin
        .firestore()
        .collection("device_tokens")
        .where("userId", "==", userId)
        .where("active", "==", true)
        .get();
    const tokens = snapshot.docs
        .map((d) => d.get("token"))
        .filter((t) => typeof t === "string" && t.length > 0);
    if (tokens.length === 0) {
        return { successCount: 0, failureCount: 0 };
    }
    // Server is authoritative for the badge — increment + override.
    if (payload.type !== "silent") {
        payload.badge = await (0, unread_counter_1.bumpUnreadCount)(userId);
    }
    const message = (0, payload_builder_1.buildMessage)(payload);
    const response = await admin.messaging().sendEachForMulticast({
        ...message,
        tokens,
    });
    await (0, token_cleanup_1.cleanupFromBatchResponse)(tokens, response);
    return {
        successCount: response.successCount,
        failureCount: response.failureCount,
    };
}
async function sendTopic(topic, payload) {
    const message = (0, payload_builder_1.buildMessage)(payload);
    await admin.messaging().send({ ...message, topic });
}
//# sourceMappingURL=triggers.js.map