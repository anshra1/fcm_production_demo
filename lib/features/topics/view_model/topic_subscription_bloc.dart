import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:fcm_production_demo/core/constants/app_constants.dart';
import 'package:fcm_production_demo/features/notifications/service/fcm_service.dart';

part 'topic_subscription_event.dart';
part 'topic_subscription_state.dart';

class TopicSubscriptionBloc
    extends Bloc<TopicSubscriptionEvent, TopicSubscriptionState> {
  TopicSubscriptionBloc({required FcmService fcmService})
      : _fcm = fcmService,
        super(TopicSubscriptionState.initial()) {
    on<TopicToggled>(_onTopicToggled);
  }

  final FcmService _fcm;

  Future<void> _onTopicToggled(
    TopicToggled event,
    Emitter<TopicSubscriptionState> emit,
  ) async {
    final isCurrentlySubscribed = state.subscriptions[event.topic] ?? false;

    // Optimistically update UI.
    final updated = Map<String, bool>.from(state.subscriptions)
      ..[event.topic] = !isCurrentlySubscribed;
    emit(TopicSubscriptionState(subscriptions: updated));

    try {
      if (isCurrentlySubscribed) {
        await _fcm.unsubscribeFromTopic(event.topic);
      } else {
        await _fcm.subscribeToTopic(event.topic);
      }
    } catch (_) {
      // Roll back on failure.
      final rolledBack = Map<String, bool>.from(state.subscriptions)
        ..[event.topic] = isCurrentlySubscribed;
      emit(TopicSubscriptionState(subscriptions: rolledBack));
    }
  }
}
