import 'package:material_ui/material_ui.dart';

class PreferencesController extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;

  bool _messageNotifications = true;

  bool _notificationSounds = true;

  ThemeMode get themeMode => _themeMode;

  bool get messageNotifications => _messageNotifications;

  bool get notificationSounds => _notificationSounds;

  bool get effectiveNotificationSounds =>
      _messageNotifications && _notificationSounds;

  // Security warnings are independent of
  // ordinary notification preferences.
  bool get securityWarningsEnabled => true;

  String get themeLabel {
    switch (_themeMode) {
      case ThemeMode.system:
        return 'System';

      case ThemeMode.light:
        return 'Light';

      case ThemeMode.dark:
        return 'Dark';
    }
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) {
      return;
    }

    _themeMode = mode;

    notifyListeners();
  }

  void setMessageNotifications(bool enabled) {
    if (_messageNotifications == enabled) {
      return;
    }

    _messageNotifications = enabled;

    notifyListeners();
  }

  void setNotificationSounds(bool enabled) {
    if (_notificationSounds == enabled) {
      return;
    }

    _notificationSounds = enabled;

    notifyListeners();
  }

  void resetPreferences() {
    final changed =
        _themeMode != ThemeMode.system ||
        !_messageNotifications ||
        !_notificationSounds;

    if (!changed) {
      return;
    }

    _themeMode = ThemeMode.system;

    _messageNotifications = true;

    _notificationSounds = true;

    notifyListeners();
  }
}

// ==========================================
// APPLICATION-WIDE PREFERENCES SCOPE
// ==========================================

class PreferencesScope extends InheritedNotifier<PreferencesController> {
  const PreferencesScope({
    super.key,
    required PreferencesController controller,
    required super.child,
  }) : super(notifier: controller);

  static PreferencesController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<PreferencesScope>()
        ?.notifier;
  }

  static PreferencesController of(BuildContext context) {
    final controller = maybeOf(context);

    if (controller == null) {
      throw FlutterError(
        'PreferencesScope was not found '
        'above this widget.',
      );
    }

    return controller;
  }
}
