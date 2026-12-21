import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/auth_result.dart';
import '../providers/auth_controller.dart';
import '../providers/user_profile_controller.dart';

class ProfileSessionBoundary extends StatefulWidget {
  const ProfileSessionBoundary({
    super.key,
    required this.authController,
    required this.profileController,
    required this.child,
  });

  final AuthController authController;

  final UserProfileController profileController;

  final Widget child;

  @override
  State<ProfileSessionBoundary> createState() => _ProfileSessionBoundaryState();
}

class _ProfileSessionBoundaryState extends State<ProfileSessionBoundary> {
  String? _synchronisedUid;

  // ========================================
  // INITIALISATION
  // ========================================

  @override
  void initState() {
    super.initState();

    widget.authController.addListener(_synchroniseSession);

    _synchroniseSession();
  }

  // ========================================
  // CONTROLLER REPLACEMENT
  // ========================================

  @override
  void didUpdateWidget(covariant ProfileSessionBoundary oldWidget) {
    super.didUpdateWidget(oldWidget);

    final authChanged = oldWidget.authController != widget.authController;

    final profileChanged =
        oldWidget.profileController != widget.profileController;

    if (authChanged) {
      oldWidget.authController.removeListener(_synchroniseSession);

      widget.authController.addListener(_synchroniseSession);
    }

    if (profileChanged) {
      unawaited(oldWidget.profileController.clearSession());
    }

    if (authChanged || profileChanged) {
      _synchronisedUid = null;

      _synchroniseSession();
    }
  }

  // ========================================
  // SESSION SYNCHRONISATION
  // ========================================

  void _synchroniseSession() {
    final authController = widget.authController;

    final profileController = widget.profileController;

    final authenticatedUid =
        authController.sessionStatus == AuthSessionStatus.authenticated
        ? authController.currentUser?.uid
        : null;

    if (authenticatedUid == null || authenticatedUid.trim().isEmpty) {
      _synchronisedUid = null;

      if (profileController.activeUid != null) {
        unawaited(profileController.clearSession());
      }

      return;
    }

    if (_synchronisedUid == authenticatedUid &&
        profileController.activeUid == authenticatedUid) {
      return;
    }

    _synchronisedUid = authenticatedUid;

    unawaited(profileController.activateSession(authenticatedUid));
  }

  // ========================================
  // RESOURCE CLEANUP
  // ========================================

  @override
  void dispose() {
    widget.authController.removeListener(_synchroniseSession);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
