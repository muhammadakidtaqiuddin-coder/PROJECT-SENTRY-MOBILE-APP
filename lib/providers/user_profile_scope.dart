import 'package:material_ui/material_ui.dart';

import 'user_profile_controller.dart';

/// Provides access to the UserProfileController
/// throughout the application widget tree.
class UserProfileScope extends InheritedNotifier<UserProfileController> {
  const UserProfileScope({
    super.key,
    required UserProfileController controller,
    required super.child,
  }) : super(notifier: controller);

  // ========================================
  // REACTIVE CONTROLLER ACCESS
  // ========================================

  static UserProfileController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<UserProfileScope>()
        ?.notifier;
  }

  static UserProfileController of(BuildContext context) {
    final controller = maybeOf(context);

    if (controller == null) {
      throw FlutterError('UserProfileScope was not found in the widget tree.');
    }

    return controller;
  }

  // ========================================
  // NON-REACTIVE CONTROLLER ACCESS
  // ========================================

  static UserProfileController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<UserProfileScope>();

    final controller = scope?.notifier;

    if (controller == null) {
      throw FlutterError('UserProfileScope was not found in the widget tree.');
    }

    return controller;
  }
}
