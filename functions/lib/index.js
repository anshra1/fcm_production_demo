"use strict";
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
exports.cleanupInvalidTokens = exports.onNotificationCreated = exports.clearUnreadCount = exports.sendToTopic = exports.sendToUser = void 0;
const admin = __importStar(require("firebase-admin"));
admin.initializeApp();
var callable_1 = require("./callable");
Object.defineProperty(exports, "sendToUser", { enumerable: true, get: function () { return callable_1.sendToUser; } });
Object.defineProperty(exports, "sendToTopic", { enumerable: true, get: function () { return callable_1.sendToTopic; } });
Object.defineProperty(exports, "clearUnreadCount", { enumerable: true, get: function () { return callable_1.clearUnreadCount; } });
var triggers_1 = require("./triggers");
Object.defineProperty(exports, "onNotificationCreated", { enumerable: true, get: function () { return triggers_1.onNotificationCreated; } });
var scheduled_1 = require("./scheduled");
Object.defineProperty(exports, "cleanupInvalidTokens", { enumerable: true, get: function () { return scheduled_1.cleanupInvalidTokens; } });
//# sourceMappingURL=index.js.map