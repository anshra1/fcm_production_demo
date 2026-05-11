import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/service_locator.dart';
import 'package:fcm_production_demo/features/topics/view_model/topic_subscription_bloc.dart';

class TopicsScreen extends StatelessWidget {
  const TopicsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<TopicSubscriptionBloc>(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Topic Subscriptions'),
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
        ),
        body: BlocBuilder<TopicSubscriptionBloc, TopicSubscriptionState>(
          builder: (context, state) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Topics let the server broadcast a message to all '
                    'subscribed devices at once — no individual token needed.',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
                ...state.subscriptions.entries.map(
                  (entry) => SwitchListTile(
                    title: Text(entry.key),
                    subtitle: Text(entry.value ? 'Subscribed' : 'Not subscribed'),
                    value: entry.value,
                    activeThumbColor: Colors.deepPurple,
                    onChanged: (_) {
                      context
                          .read<TopicSubscriptionBloc>()
                          .add(TopicToggled(entry.key));
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
