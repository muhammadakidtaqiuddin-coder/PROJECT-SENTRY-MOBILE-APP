import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';

import '../../models/simulation_scenario.dart';
import '../../models/risk_assessment.dart';

import '../../providers/messaging_controller.dart';
import '../../providers/security_controller.dart';

import '../../widgets/security/risk_status_indicator.dart';

class ScenarioPickerScreen extends StatefulWidget {
  const ScenarioPickerScreen({
    super.key,
    required this.messagingController,
    required this.securityController,
  });

  final MessagingController messagingController;
  final SecurityController securityController;

  @override
  State<ScenarioPickerScreen> createState() => _ScenarioPickerScreenState();
}

class _ScenarioPickerScreenState extends State<ScenarioPickerScreen> {
  String? _selectedUserId;

  SimulationScenario _selectedScenario = SimulationScenario.normal;

  @override
  void initState() {
    super.initState();

    final contacts = widget.messagingController.contacts;

    if (contacts.isNotEmpty) {
      _selectedUserId = contacts.first.id;
    }
  }

  void _applyScenario() {
    if (!kDebugMode) {
      return;
    }

    final userId = _selectedUserId;

    if (userId == null) {
      return;
    }

    final contact = widget.messagingController.getUserById(userId);

    if (contact == null ||
        userId == widget.messagingController.currentUser.id) {
      return;
    }

    final assessment = _selectedScenario.createAssessment(userId: userId);

    final accepted = widget.securityController.updateAssessment(assessment);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          accepted
              ? 'Simulation applied to '
                    '${contact.displayName}.'
              : 'Assessment was not updated.',
        ),
      ),
    );
  }

  Future<void> _resetScenarios() async {
    if (!kDebugMode) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reset simulations?'),

          content: const Text(
            'This will restore the original mock '
            'risk assessments for all contacts.',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Reset'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) {
      return;
    }

    widget.securityController.resetMockAssessments();

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Mock assessments restored.')));
  }

  Widget _buildSimulationNotice() {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingMd),

      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,

        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Icon(
                Icons.science_outlined,
                color: theme.colorScheme.onPrimaryContainer,
              ),

              const SizedBox(width: AppConstants.spacingSm),

              Expanded(
                child: Text(
                  'Developer simulation mode',

                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppConstants.spacingSm),

          Text(
            'These scenarios generate fictional risk '
            'assessments for prototype demonstrations. '
            'They do not perform actual ML inference.',

            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactSelector() {
    final contacts = widget.messagingController.contacts;

    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Target account',
        border: OutlineInputBorder(),
      ),

      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: const Key('scenario_contact_selector'),

          value: _selectedUserId,
          isExpanded: true,

          hint: const Text('Select a contact'),

          items: contacts.map((contact) {
            return DropdownMenuItem<String>(
              value: contact.id,

              child: Text(contact.displayName, overflow: TextOverflow.ellipsis),
            );
          }).toList(),

          onChanged: (value) {
            setState(() {
              _selectedUserId = value;
            });
          },
        ),
      ),
    );
  }

  Widget _buildScenarioTile(SimulationScenario scenario) {
    final theme = Theme.of(context);

    final selected = _selectedScenario == scenario;

    return Card(
      color: selected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surface,

      margin: const EdgeInsets.only(bottom: AppConstants.spacingSm),

      child: ListTile(
        key: ValueKey('scenario_${scenario.name}'),

        selected: selected,

        contentPadding: const EdgeInsets.all(AppConstants.spacingMd),

        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,

          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
        ),

        title: Text(
          scenario.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: AppConstants.spacingXs),

          child: Text(scenario.description),
        ),

        onTap: () {
          setState(() {
            _selectedScenario = scenario;
          });
        },
      ),
    );
  }

  Widget _buildExpectedAssessment() {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(AppConstants.cardPadding),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              'Expected simulated assessment',

              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: AppConstants.spacingMd),

            Row(
              children: [
                RiskStatusIndicator(
                  level: _selectedScenario.riskLevel,
                  showLow: true,
                ),

                const Spacer(),

                Text(
                  _selectedScenario.simulatedScore.toStringAsFixed(2),

                  style: theme.textTheme.headlineSmall,
                ),
              ],
            ),

            const Divider(height: 32),

            const Text(
              'Simulated behavioural indicators',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: AppConstants.spacingSm),

            if (_selectedScenario.signals.isEmpty)
              const Text('No unusual indicators.')
            else
              for (final signal in _selectedScenario.signals)
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: AppConstants.spacingSm,
                  ),

                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 18),

                      const SizedBox(width: AppConstants.spacingSm),

                      Expanded(child: Text(signal.label)),
                    ],
                  ),
                ),

            const SizedBox(height: AppConstants.spacingSm),

            const Text(
              'The score is a demonstration value, '
              'not an ML prediction.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentAssessment() {
    return ListenableBuilder(
      listenable: widget.securityController,

      builder: (context, child) {
        final userId = _selectedUserId;

        final assessment = userId == null
            ? null
            : widget.securityController.getAssessment(userId);

        return Card(
          margin: EdgeInsets.zero,

          child: Padding(
            padding: const EdgeInsets.all(AppConstants.cardPadding),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const Text(
                  'Current applied assessment',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),

                const SizedBox(height: AppConstants.spacingSm),

                RiskStatusIndicator(
                  key: const Key('current_simulation_indicator'),

                  level: assessment?.level,
                  showLow: true,
                  showUnknown: true,
                ),

                const SizedBox(height: AppConstants.spacingSm),

                Text(assessment?.sourceLabel ?? 'No assessment available.'),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scenario Picker')),
        body: const Center(
          child: Text(
            'Simulation is available only '
            'in debug builds.',
          ),
        ),
      );
    }

    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Scenario Picker')),

      body: SafeArea(
        top: false,

        child: ListView(
          key: const Key('scenario_picker_list'),

          padding: const EdgeInsets.all(AppConstants.screenPadding),

          children: [
            _buildSimulationNotice(),

            const SizedBox(height: AppConstants.spacingLg),

            _buildContactSelector(),

            const SizedBox(height: AppConstants.spacingLg),

            _buildCurrentAssessment(),

            const SizedBox(height: AppConstants.spacingLg),

            Text('Simulation scenario', style: theme.textTheme.titleMedium),

            const SizedBox(height: AppConstants.spacingMd),

            for (final scenario in SimulationScenario.values)
              _buildScenarioTile(scenario),

            const SizedBox(height: AppConstants.spacingLg),

            _buildExpectedAssessment(),

            const SizedBox(height: AppConstants.spacingLg),

            FilledButton.icon(
              key: const Key('apply_simulation_button'),

              onPressed: _selectedUserId == null ? null : _applyScenario,

              icon: const Icon(Icons.play_arrow),

              label: const Text('Apply simulation'),
            ),

            const SizedBox(height: AppConstants.spacingSm),

            OutlinedButton.icon(
              key: const Key('reset_simulation_button'),

              onPressed: _resetScenarios,

              icon: const Icon(Icons.restart_alt),

              label: const Text('Reset simulated assessments'),
            ),

            const SizedBox(height: AppConstants.spacingLg),

            Text(
              'Simulation settings are stored locally '
              'and will reset when the mock session ends.',

              textAlign: TextAlign.center,

              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
