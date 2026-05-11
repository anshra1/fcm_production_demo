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
exports.clearUnreadCount = exports.sendToTopic = exports.sendToUser = void 0;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const logger = __importStar(require("firebase-functions/logger"));
const payload_builder_1 = require("./payload_builder");
const token_cleanup_1 = require("./token_cleanup");
const unread_counter_1 = require("./unread_counter");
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
exports.sendToUser = (0, https_1.onCall)({ region: "us-central1", maxInstances: 10 }, async (request) => {
    // In a real app you'd check request.auth?.uid against an admin claim or
    // verify the caller is allowed to send to this user. For the demo we
    // require any authenticated caller.
    if (!request.auth) {
        throw new https_1.HttpsError("unauthenticated", "Sign-in required.");
    }
    const { userId, payload } = request.data;
    if (!userId || !payload?.title) {
        throw new https_1.HttpsError("invalid-argument", "userId and payload.title required.");
    }
    const tokens = await fetchActiveTokens(userId);
    if (tokens.length === 0) {
        logger.warn(`No active tokens for user ${userId}`);
        return { successCount: 0, failureCount: 0, invalidTokensRemoved: 0 };
    }
    // Increment unread BEFORE building the payload so the badge in the
    // outgoing message reflects the post-send count. Caller-supplied badge
    // (if any) is overridden — server is the source of truth.
    if (payload.type !== "silent") {
        payload.badge = await (0, unread_counter_1.bumpUnreadCount)(userId);
    }
    const baseMessage = (0, payload_builder_1.buildMessage)(payload);
    const response = await admin.messaging().sendEachForMulticast({
        ...baseMessage,
        tokens,
    });
    const removed = await (0, token_cleanup_1.cleanupFromBatchResponse)(tokens, response);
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
});
/**
 * sendToTopic
 *
 * Topics let the server broadcast without storing per-device tokens.
 * Drawback: no per-recipient error reporting, no token cleanup possible.
 * Best for: news, marketing, anything where exact delivery doesn't matter.
 */
exports.sendToTopic = (0, https_1.onCall)({ region: "us-central1" }, async (request) => {
    if (!request.auth) {
        throw new https_1.HttpsError("unauthenticated", "Sign-in required.");
    }
    const { topic, payload } = request.data;
    if (!topic || !payload?.title) {
        throw new https_1.HttpsError("invalid-argument", "topic and payload.title required.");
    }
    const baseMessage = (0, payload_builder_1.buildMessage)(payload);
    const messageId = await admin.messaging().send({
        ...baseMessage,
        topic,
    });
    logger.info("sendToTopic complete", { topic, messageId });
    return { messageId };
});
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
exports.clearUnreadCount = (0, https_1.onCall)({ region: "us-central1" }, async (request) => {
    if (!request.auth) {
        throw new https_1.HttpsError("unauthenticated", "Sign-in required.");
    }
    const userId = request.auth.uid;
    await (0, unread_counter_1.resetUnreadCount)(userId);
    // Silent badge-clear push. apns.badge=0 removes the dot on iOS.
    // Android badges are auto-cleared when the user opens the app, so this
    // is iOS-targeted (but harmless on Android).
    const tokens = await fetchActiveTokens(userId);
    if (tokens.length > 0) {
        try {
            await admin.messaging().sendEachForMulticast({
                tokens,
                data: { type: "silent", badge: "0" },
                apns: {
                    headers: { "apns-priority": "5" },
                    payload: { aps: { "content-available": 1, badge: 0 } },
                },
                android: { priority: "normal" },
            });
        }
        catch (e) {
            logger.warn("Badge-clear push failed (non-fatal)", e);
        }
    }
    return { cleared: true };
});
async function fetchActiveTokens(userId) {
    const snapshot = await admin
        .firestore()
        .collection("device_tokens")
        .where("userId", "==", userId)
        .where("active", "==", true)
        .get();
    // Dedupe — same physical device can register more than once during dev.
    const tokens = new Set();
    snapshot.forEach((doc) => {
        const t = doc.get("token");
        if (typeof t === "string" && t.length > 0)
            tokens.add(t);
    });
    return Array.from(tokens);
}
//# sourceMappingURL=callable.js.map