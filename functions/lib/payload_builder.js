"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.buildMessage = buildMessage;
/**
 * Builds an FCM v1 message from our domain payload.
 *
 * Key production decisions encoded here:
 *
 * 1. We ALWAYS include a `data` block so the client gets a structured payload
 *    in every app state (foreground/background/terminated, Android/iOS).
 *
 * 2. We include the `notification` block ONLY for non-silent messages. The
 *    presence of `notification` is what makes the OS auto-display a banner
 *    when the app is backgrounded/terminated. For silent (data-only) pushes
 *    we omit it entirely.
 *
 * 3. We set platform-specific overrides (Android channel, iOS APNS headers)
 *    so the same logical message renders correctly on both platforms.
 *
 * 4. content-available + apns-priority "5" are required on iOS to deliver
 *    silent pushes when the app is backgrounded.
 */
function buildMessage(payload) {
    const isSilent = payload.type === "silent";
    const channelId = pickAndroidChannel(payload);
    // Group key — clients use the same constant so OS-level grouping works
    // across both auto-displayed (FCM-triggered) and manually-shown
    // (flutter_local_notifications) banners.
    const threadId = payload.threadId ?? "fcm_inbox_group";
    // The data block. All values must be strings — FCM rejects non-strings.
    const data = {
        ...(payload.data ?? {}),
        type: payload.type ?? "plain",
    };
    if (payload.route)
        data.route = payload.route;
    if (payload.imageUrl)
        data.image_url = payload.imageUrl;
    if (payload.messageId)
        data.message_id = payload.messageId;
    // Fallback title/body in data so we can render even when notification block
    // is omitted (e.g., silent → upgraded to local notif by client).
    data.title = payload.title;
    data.body = payload.body;
    const message = {
        data,
        android: {
            // High priority gets through Doze mode; "normal" may be deferred for
            // hours on idle devices. Use "high" sparingly — quotas exist.
            priority: payload.priority === "normal" ? "normal" : "high",
            // TTL: 0 = "deliver now or drop". 4 weeks is FCM's default max.
            ttl: 60 * 60 * 1000, // 1 hour
            ...(isSilent
                ? {} // No notification block at all → silent.
                : {
                    notification: {
                        title: payload.title,
                        body: payload.body,
                        channelId,
                        ...(payload.imageUrl ? { imageUrl: payload.imageUrl } : {}),
                        // Tells Android to keep notifications grouped under our app.
                        tag: payload.messageId,
                        // OS-level group: 2+ notifications with the same key collapse
                        // into a single expandable summary. Critical for high-volume
                        // apps (chat, social) — without it the shade gets crowded.
                        notificationCount: payload.badge,
                    },
                }),
        },
        apns: {
            headers: {
                // 10 = immediate delivery (visible). 5 = power-conserving (silent).
                "apns-priority": isSilent ? "5" : "10",
                // Topic = iOS bundle id. Required for some configurations.
                // Firebase auto-fills this if registered in console; safe to omit.
            },
            payload: {
                aps: isSilent
                    ? {
                        // Silent push on iOS: no alert/sound/badge, app gets background time.
                        "content-available": 1,
                    }
                    : {
                        alert: {
                            title: payload.title,
                            body: payload.body,
                        },
                        sound: "default",
                        // Per-notification badge count. Server should compute the
                        // user's *total* unread count and pass it; iOS displays this
                        // exact number, not a delta.
                        ...(typeof payload.badge === "number"
                            ? { badge: payload.badge }
                            : {}),
                        // threadId groups notifications on the lock screen.
                        "thread-id": threadId,
                        // mutable-content lets a Notification Service Extension modify
                        // the payload (e.g. download an image) before display.
                        "mutable-content": payload.imageUrl ? 1 : 0,
                    },
            },
            ...(payload.imageUrl && !isSilent
                ? {
                    fcmOptions: {
                        imageUrl: payload.imageUrl,
                    },
                }
                : {}),
        },
    };
    // Top-level notification block: required for OS-level display when app is
    // not in foreground. We mirror title/body here for backward compatibility.
    if (!isSilent) {
        message.notification = {
            title: payload.title,
            body: payload.body,
            ...(payload.imageUrl ? { imageUrl: payload.imageUrl } : {}),
        };
    }
    return message;
}
function pickAndroidChannel(payload) {
    // Channels mirror the IDs created on the client in LocalNotificationService.
    // Mismatched IDs = notifications fall back to a generic "Misc" channel.
    if (payload.type === "silent")
        return "fcm_silent_channel";
    if (payload.type === "actions" || payload.priority === "high") {
        return "fcm_high_priority_channel";
    }
    return "fcm_default_channel";
}
//# sourceMappingURL=payload_builder.js.map