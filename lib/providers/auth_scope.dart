import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';

class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  // ========================================
  // OPTIONAL AUTHENTICATION CONTROLLER
  // ========================================

  static AuthController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AuthScope>()?.notifier;
  }

  // ========================================
  // REQUIRED AUTHENTICATION CONTROLLER
  // ========================================

  static AuthController of(BuildContext context) {
    final controller = maybeOf(context);

    if (controller == null) {
      throw FlutterError(
        'AuthScope.of() was called with a context '
        'that does not contain an AuthScope.\n'
        'Ensure that the widget is located beneath '
        'an AuthScope in the widget tree.',
      );
    }

    return controller;
  }

  // ========================================
  // NON-LISTENING CONTROLLER ACCESS
  // ========================================

  static AuthController read(BuildContext context) {
    final controller = context
        .getInheritedWidgetOfExactType<AuthScope>()
        ?.notifier;

    if (controller == null) {
      throw FlutterError(
        'AuthScope.read() was called with a context '
        'that does not contain an AuthScope.',
      );
    }

    return controller;
  }
}
