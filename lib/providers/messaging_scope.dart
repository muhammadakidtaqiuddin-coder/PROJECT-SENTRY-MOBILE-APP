import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter/widgets.dart';

import 'messaging_controller_contracts.dart';

/// Borrows both reactive messaging controllers from the session boundary.
/// Descendants can subscribe to changes or read without subscribing.
class MessagingScope extends InheritedNotifier<foundation.Listenable> {
  MessagingScope({
    super.key,
    required this.conversations,
    required this.messages,
    required super.child,
  }) : super(notifier: foundation.Listenable.merge([conversations, messages]));

  final ConversationControllerContract conversations;
  final MessageControllerContract messages;

  static MessagingScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MessagingScope>();

  static MessagingScope of(BuildContext context) {
    final scope = maybeOf(context);
    if (scope == null) {
      throw foundation.FlutterError(
        'MessagingScope was not found in the widget tree.',
      );
    }
    return scope;
  }

  static MessagingScope read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<MessagingScope>();
    if (scope == null) {
      throw foundation.FlutterError(
        'MessagingScope was not found in the widget tree.',
      );
    }
    return scope;
  }
}
