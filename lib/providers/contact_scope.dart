import 'package:material_ui/material_ui.dart';

import 'contact_controller.dart';

/// Exposes contact state to descendants without owning the controller.
class ContactScope extends InheritedNotifier<ContactController> {
  const ContactScope({
    super.key,
    required ContactController controller,
    required super.child,
  }) : super(notifier: controller);

  static ContactController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ContactScope>()?.notifier;

  static ContactController of(BuildContext context) {
    final controller = maybeOf(context);
    if (controller == null) {
      throw FlutterError('ContactScope was not found in the widget tree.');
    }
    return controller;
  }

  static ContactController read(BuildContext context) {
    final controller = context
        .getInheritedWidgetOfExactType<ContactScope>()
        ?.notifier;
    if (controller == null) {
      throw FlutterError('ContactScope was not found in the widget tree.');
    }
    return controller;
  }
}
