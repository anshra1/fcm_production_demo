part of 'topic_subscription_bloc.dart';

class TopicSubscriptionState extends Equatable {
  const TopicSubscriptionState({required this.subscriptions});

  final Map<String, bool> subscriptions;

  factory TopicSubscriptionState.initial() => TopicSubscriptionState(
        subscriptions: {
          AppConstants.topicGeneral: false,
          AppConstants.topicNews: false,
          AppConstants.topicPromo: false,
        },
      );

  @override
  List<Object> get props => [subscriptions];
}
