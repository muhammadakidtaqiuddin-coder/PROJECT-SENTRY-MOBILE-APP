import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';

import '../../providers/messaging_controller.dart';
import '../../providers/security_controller.dart';

import 'scenario_picker_screen.dart';

class DeveloperOptionsScreen extends StatelessWidget {
  const DeveloperOptionsScreen({
    super.key,
    required this.messagingController,
    required this.securityController,
  });

  final MessagingController messagingController;
  final SecurityController securityController;

  void _openScenarioPicker(BuildContext context) {
    if (!kDebugMode) {
      return;
    }

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScenarioPickerScreen(
          messagingController: messagingController,
          securityController: securityController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Developer Options')),

      body: !kDebugMode
          ? const Center(child: Text('Developer options are unavailable.'))
          : SafeArea(
              top: false,

              child: ListView(
                padding: const EdgeInsets.all(AppConstants.screenPadding),

                children: [
                  Container(
                    padding: const EdgeInsets.all(AppConstants.spacingMd),

                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,

                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusMd,
                      ),
                    ),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Icon(
                          Icons.code,
                          color: theme.colorScheme.onPrimaryContainer,
                          size: 32,
                        ),

                        const SizedBox(height: AppConstants.spacingSm),

                        Text(
                          'Research prototype',

                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: AppConstants.spacingSm),

                        Text(
                          'These tools are intended '
                          'for development, controlled '
                          'testing and FYP demonstrations.',

                          style: TextStyle(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppConstants.spacingLg),

                  Text('Simulation tools', style: theme.textTheme.titleMedium),

                  const SizedBox(height: AppConstants.spacingSm),

                  Card(
                    child: ListTile(
                      key: const Key('open_scenario_picker'),

                      leading: const Icon(Icons.science_outlined),

                      title: const Text('Scenario Picker'),

                      subtitle: const Text(
                        'Configure simulated account '
                        'risk assessments.',
                      ),

                      trailing: const Icon(Icons.chevron_right),

                      onTap: () {
                        _openScenarioPicker(context);
                      },
                    ),
                  ),

                  const SizedBox(height: AppConstants.spacingLg),

                  ListenableBuilder(
                    listenable: securityController,

                    builder: (context, child) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(
                            AppConstants.cardPadding,
                          ),

                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,

                            children: [
                              Text(
                                'Simulation overview',

                                style: theme.textTheme.titleMedium,
                              ),

                              const Divider(height: 24),

                              Text(
                                'Total assessments: '
                                '${securityController.assessments.length}',
                              ),

                              const SizedBox(height: 8),

                              Text(
                                'MEDIUM risk: '
                                '${securityController.mediumRiskCount}',
                              ),

                              const SizedBox(height: 8),

                              Text(
                                'HIGH risk: '
                                '${securityController.highRiskCount}',
                              ),

                              const SizedBox(height: 8),

                              Text(
                                'Flagged accounts: '
                                '${securityController.flaggedAccountCount}',
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: AppConstants.spacingLg),

                  const Text(
                    'SENTRY ML engine: Not connected.\n'
                    'Firebase backend: Not connected.\n'
                    'Assessment source: Mock data.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
    );
  }
}
