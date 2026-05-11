import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';

class MessageDetailScreen extends StatelessWidget {
  const MessageDetailScreen({
    super.key,
    required this.messageId,
    this.message,
  });

  final String messageId;
  final PushMessage? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) {
      // Reached via deep link with no in-memory message (e.g. terminated launch).
      // In production you'd fetch from Firestore by messageId here.
      return Scaffold(
        appBar: AppBar(title: const Text('Message')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final msg = message!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Message Detail'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (msg.imageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  msg.imageUrl!,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              msg.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              DateFormat('EEEE, MMMM d, y • h:mm a').format(msg.receivedAt),
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Text(msg.body, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 24),
            const Divider(),
            const Text('Raw Payload',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                msg.data.toString(),
                style:
                    const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            if (msg.route != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.link, size: 16, color: Colors.deepPurple),
                  const SizedBox(width: 4),
                  Text(
                    'Deep link: ${msg.route}',
                    style: const TextStyle(color: Colors.deepPurple),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
