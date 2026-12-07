
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/models/risk_level.dart';

import 'package:project_sentry_mobile_app/providers/messaging_controller.dart';
import 'package:project_sentry_mobile_app/providers/security_controller.dart';

import 'package:project_sentry_mobile_app/screens/chats/chat_screen.dart';
import 'package:project_sentry_mobile_app/screens/security/risk_details_screen.dart';

import 'package:project_sentry_mobile_app/widgets/chats/message_input_bar.dart';

import 'package:project_sentry_mobile_app/widgets/security/risk_status_indicator.dart';

// ==========================================
// TEST HELPERS
// ==========================================

Future<void> launchSecurityApp(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: const MainNavigation(),
      routes: AppRoutes.routes,
    ),
  );

  await tester.pumpAndSettle();
}

Finder conversationTile(
  String conversationId,
) {
  return find.byKey(
    ValueKey(conversationId),
  );
}

Finder conversationListScrollable() {
  return find.descendant(
    of: find.byKey(
      const PageStorageKey(
        'conversation_list',
      ),
    ),
    matching: find.byType(Scrollable),
  );
}

Future<void> revealConversation(
  WidgetTester tester,
  String conversationId,
) async {
  final tile = conversationTile(
    conversationId,
  );

  await tester.scrollUntilVisible(
    tile,
    150,
    scrollable: conversationListScrollable(),
  );

  await tester.pumpAndSettle();

  expect(tile, findsOneWidget);
}

Future<void> openConversation(
  WidgetTester tester,
  String conversationId,
) async {
  await revealConversation(
    tester,
    conversationId,
  );

  await tester.tap(
    conversationTile(conversationId),
  );

  await tester.pumpAndSettle();
}

Future<void> launchDirectChat(
  WidgetTester tester, {
  required MessagingController messagingController,
  required SecurityController securityController,
  String conversationId = 'conv_001',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ChatScreen(
        controller: messagingController,
        securityController: securityController,
        conversationId: conversationId,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> openRiskDetails(
  WidgetTester tester,
) async {
  final detailsButton = find.byKey(
    const Key('view_risk_details_button'),
  );

  await tester.ensureVisible(
    detailsButton,
  );

  await tester.tap(detailsButton);

  await tester.pumpAndSettle();
}

// ==========================================
// TEST SUITE
// ==========================================

void main() {
  final banner = find.byKey(
    const Key('security_warning_banner'),
  );

  group('Security integration', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets(
      'Normal conversation has no warning',
      (tester) async {
        await launchSecurityApp(tester);

        await openConversation(
          tester,
          'conv_001',
        );

        expect(
          find.byType(ChatScreen),
          findsOneWidget,
        );

        expect(
          banner,
          findsNothing,
        );
      },
    );

    // ======================================
    // TEST 02
    // ======================================

    testWidgets(
      'Daniel conversation displays medium warning',
      (tester) async {
        await launchSecurityApp(tester);

        await openConversation(
          tester,
          'conv_002',
        );

        expect(
          banner,
          findsOneWidget,
        );

        expect(
          find.text(
            'MEDIUM — Unusual activity',
          ),
          findsOneWidget,
        );
      },
    );

    // ======================================
    // TEST 03
    // ======================================

    testWidgets(
      'Farah conversation displays high warning',
      (tester) async {
        await launchSecurityApp(tester);

        await openConversation(
          tester,
          'conv_003',
        );

        expect(
          banner,
          findsOneWidget,
        );

        expect(
          find.text(
            'HIGH — Potential account compromise',
          ),
          findsOneWidget,
        );
      },
    );

    // ======================================
    // TEST 04
    // ======================================

    testWidgets(
      'Conversation list displays medium risk',
      (tester) async {
        await launchSecurityApp(tester);

        await revealConversation(
          tester,
          'conv_002',
        );

        final tile = conversationTile(
          'conv_002',
        );

        expect(
          find.descendant(
            of: tile,
            matching: find.byType(
              RiskStatusIndicator,
            ),
          ),
          findsOneWidget,
        );

        expect(
          find.descendant(
            of: tile,
            matching: find.text('MEDIUM'),
          ),
          findsOneWidget,
        );
      },
    );

    // ======================================
    // TEST 05
    // ======================================

    testWidgets(
      'Conversation list displays high risk',
      (tester) async {
        await launchSecurityApp(tester);

        await revealConversation(
          tester,
          'conv_003',
        );

        final tile = conversationTile(
          'conv_003',
        );

        expect(
          find.descendant(
            of: tile,
            matching: find.text('HIGH'),
          ),
          findsOneWidget,
        );
      },
    );

    // ======================================
    // TEST 06
    // ======================================

    testWidgets(
      'Normal conversation has no risk indicator',
      (tester) async {
        await launchSecurityApp(tester);

        await revealConversation(
          tester,
          'conv_001',
        );

        final tile = conversationTile(
          'conv_001',
        );

        expect(
          find.descendant(
            of: tile,
            matching: find.byType(
              RiskStatusIndicator,
            ),
          ),
          findsNothing,
        );
      },
    );

    // ======================================
    // TEST 07
    // ======================================

    testWidgets(
      'Warning opens account-specific risk details',
      (tester) async {
        await launchSecurityApp(tester);

        await openConversation(
          tester,
          'conv_003',
        );

        await openRiskDetails(tester);

        expect(
          find.byType(RiskDetailsScreen),
          findsOneWidget,
        );

        expect(
          find.text('Farah Mahmood'),
          findsOneWidget,
        );

        expect(
          find.text('HIGH'),
          findsOneWidget,
        );

        final details =
            tester.widget<RiskDetailsScreen>(
          find.byType(RiskDetailsScreen),
        );

        expect(
          details.assessment.userId,
          'user_004',
        );

        expect(
          details.assessment.level,
          RiskLevel.high,
        );
      },
    );

    // ======================================
    // TEST 08
    // ======================================

    testWidgets(
      'Warning persists after returning from details',
      (tester) async {
        await launchSecurityApp(tester);

        await openConversation(
          tester,
          'conv_003',
        );

        await openRiskDetails(tester);

        await tester.pageBack();

        await tester.pumpAndSettle();

        expect(
          find.byType(ChatScreen),
          findsOneWidget,
        );

        expect(
          banner,
          findsOneWidget,
        );
      },
    );

    // ======================================
    // TEST 09
    // ======================================

    testWidgets(
      'High risk does not disable local messaging',
      (tester) async {
        await launchSecurityApp(tester);

        await openConversation(
          tester,
          'conv_003',
        );

        final composer = find.descendant(
          of: find.byType(MessageInputBar),
          matching: find.byType(TextField),
        );

        await tester.enterText(
          composer,
          'I will verify your identity first.',
        );

        await tester.pump();

        await tester.tap(
          find.byKey(
            const Key(
              'send_message_button',
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(
          find.text(
            'I will verify your identity first.',
          ),
          findsOneWidget,
        );

        expect(
          banner,
          findsOneWidget,
        );

        final field = tester.widget<TextField>(
          composer,
        );

        expect(
          field.controller!.text,
          isEmpty,
        );
      },
    );

    // ======================================
    // TEST 10
    // ======================================

    testWidgets(
      'Open conversation reacts to risk escalation',
      (tester) async {
        final messaging = MessagingController();

        final security = SecurityController();

        addTearDown(messaging.dispose);
        addTearDown(security.dispose);

        await launchDirectChat(
          tester,
          messagingController: messaging,
          securityController: security,
        );

        expect(
          banner,
          findsNothing,
        );

        final accepted = security.simulateRisk(
          userId: 'user_002',
          level: RiskLevel.high,
        );

        expect(accepted, isTrue);

        await tester.pumpAndSettle();

        expect(
          banner,
          findsOneWidget,
        );

        expect(
          find.text(
            'HIGH — Potential account compromise',
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(
          const SizedBox.shrink(),
        );
      },
    );

    // ======================================
    // TEST 11
    // ======================================

    testWidgets(
      'Low reassessment removes elevated warning',
      (tester) async {
        final messaging = MessagingController();

        final security = SecurityController();

        addTearDown(messaging.dispose);
        addTearDown(security.dispose);

        await launchDirectChat(
          tester,
          messagingController: messaging,
          securityController: security,
          conversationId: 'conv_003',
        );

        expect(
          banner,
          findsOneWidget,
        );

        final accepted = security.simulateRisk(
          userId: 'user_004',
          level: RiskLevel.low,
        );

        expect(accepted, isTrue);

        await tester.pumpAndSettle();

        expect(
          banner,
          findsNothing,
        );

        expect(
          find.byType(MessageInputBar),
          findsOneWidget,
        );

        await tester.pumpWidget(
          const SizedBox.shrink(),
        );
      },
    );

    // ======================================
    // TEST 12
    // ======================================

    testWidgets(
      'Unavailable assessment is not labelled low',
      (tester) async {
        final messaging = MessagingController();

        final security = SecurityController(
          loadMockData: false,
        );

        addTearDown(messaging.dispose);
        addTearDown(security.dispose);

        await launchDirectChat(
          tester,
          messagingController: messaging,
          securityController: security,
        );

        expect(
          banner,
          findsNothing,
        );

        expect(
          find.text('LOW'),
          findsNothing,
        );

        expect(
          find.byType(MessageInputBar),
          findsOneWidget,
        );

        expect(
          security.getRiskLevel('user_002'),
          isNull,
        );

        await tester.pumpWidget(
          const SizedBox.shrink(),
        );
      },
    );
  });
}
