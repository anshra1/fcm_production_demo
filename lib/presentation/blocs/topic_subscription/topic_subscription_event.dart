part of 'topic_subscription_bloc.dart';

abstract class TopicSubscriptionEvent extends Equatable {
  const TopicSubscriptionEvent();

  @override
  List<Object?> get props => [];
}

class TopicToggled extends TopicSubscriptionEvent {
  const TopicToggled(this.topic);
  final String topic;

  @override
  List<Object> get props => [topic];
}
