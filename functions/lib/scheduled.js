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
exports.cleanupInvalidTokens = void 0;
const admin = __importStar(require("firebase-admin"));
const scheduler_1 = require("firebase-functions/v2/scheduler");
const logger = __importStar(require("firebase-functions/logger"));
/**
 * Runs daily. Deactivates tokens that haven't been refreshed in 90 days.
 *
 * Why 90 days?
 *  - Android FCM tokens are valid until invalidated, but inactive devices
 *    (uninstalled apps) stop sending refresh signals.
 *  - 90 days is a common heuristic — long enough to not lose dormant users,
 *    short enough to keep your token table from accumulating dead weight.
 *  - Inactive tokens cost you nothing to keep, but every send-multicast
 *    payload includes them in the batch — slows things down at scale.
 *
 * In production you'd also have a per-token "last seen" timestamp that the
 * client refreshes on every app launch; we keep it simple here.
 */
exports.cleanupInvalidTokens = (0, scheduler_1.onSchedule)({ schedule: "every day 03:00", region: "us-central1", timeZone: "UTC" }, async () => {
    const cutoff = admin.firestore.Timestamp.fromDate(new Date(Date.now() - 90 * 24 * 60 * 60 * 1000));
    const snapshot = await admin
        .firestore()
        .collection("device_tokens")
        .where("active", "==", true)
        .where("updatedAt", "<", cutoff)
        .limit(500) // Single batch limit; rerun next day if more.
        .get();
    if (snapshot.empty) {
        logger.info("No stale tokens to clean up.");
        return;
    }
    const batch = admin.firestore().batch();
    snapshot.forEach((doc) => {
        batch.update(doc.ref, {
            active: false,
            deactivatedAt: admin.firestore.FieldValue.serverTimestamp(),
            deactivationReason: "stale_90d",
        });
    });
    await batch.commit();
    logger.info(`Deactivated ${snapshot.size} stale tokens (>90d old)`);
});
//# sourceMappingURL=scheduled.js.map