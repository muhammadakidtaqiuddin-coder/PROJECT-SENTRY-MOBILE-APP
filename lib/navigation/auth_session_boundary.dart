import 'package:material_ui/material_ui.dart';

import '../models/auth_result.dart';
import '../providers/auth_controller.dart';

// ==========================================
// AUTHENTICATION SESSION BOUNDARY
// ==========================================

class AuthSessionBoundary extends StatelessWidget {
  const AuthSessionBoundary({
    super.key,
    required this.controller,
    required this.child,
  });

  final AuthController controller;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,

      builder: (context, child) {
        final sessionStatus = controller.sessionStatus;

        final userId = sessionStatus == AuthSessionStatus.authenticated
            ? controller.currentUser?.uid
            : null;

        // The navigation tree is recreated whenever
        // the authentication status or user changes.
        //
        // Loading-state and operation-result updates
        // do not reset the navigation tree.

        final sessionIdentity = (sessionStatus, userId);

        return KeyedSubtree(key: ValueKey(sessionIdentity), child: child!);
      },

      child: child,
    );
  }
}
