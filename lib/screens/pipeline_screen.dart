// Gene - Dec, 28, 2026: Multi-Step Pipelines screen to build, schedule, and run chained file automation workflows.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/pipeline_workflow.dart';
import '../providers/pipeline_provider.dart';
import '../services/window_service.dart';
import '../theme/app_theme.dart';
import '../widgets/global_activity_dock.dart';
import '../widgets/help_shortcut_wrapper.dart';
import '../widgets/log_console_panel.dart';
import '../widgets/notification_settings_dialog.dart';
import '../widgets/theme_toggle_button.dart';

class PipelineScreen extends StatefulWidget {
  const PipelineScreen({super.key});

  @override
  State<PipelineScreen> createState() => _PipelineScreenState();
}

class _PipelineScreenState extends State<PipelineScreen> {
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<PipelineProvider>();
      if (provider.pipelines.isEmpty) {
        provider.loadForCurrentProfile();
      }
    });
  }

  Future<void> _showCreateOrEditDialog(
    BuildContext context,
    PipelineProvider provider, {
    PipelineWorkflow? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final steps = List<PipelineStep>.from(
      existing?.steps ??
          const [
            PipelineStep(
              id: 'step_count',
              type: PipelineStepType.count,
              label: 'Pre-flight Count',
            ),
            PipelineStep(
              id: 'step_copy',
              type: PipelineStepType.copy,
              label: 'Mirror Copy (SHA-256)',
              overrides: {'verifyMode': 'sha256'},
            ),
          ],
    );
    bool scheduleEnabled = existing?.scheduleEnabled ?? false;
    bool waitForIdle = existing?.waitForServerIdle ?? false;
    int hour = existing?.scheduleHour ?? 2;
    int minute = existing?.scheduleMinute ?? 0;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: ctx.cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                width: 640,
                height: 540,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        existing == null ? 'New Pipeline' : 'Edit Pipeline',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: ctx.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Pipeline Name',
                                hintText: 'Nightly Backup & Verify',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: descCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Description',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 14,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                value: scheduleEnabled,
                                onChanged: (v) =>
                                    setDialogState(() => scheduleEnabled = v),
                              ),
                              Text(
                                'Daily at ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
                              ),
                              if (scheduleEnabled)
                                TextButton(
                                  onPressed: () async {
                                    final picked = await showTimePicker(
                                      context: ctx,
                                      initialTime: TimeOfDay(
                                        hour: hour,
                                        minute: minute,
                                      ),
                                    );
                                    if (picked != null) {
                                      setDialogState(() {
                                        hour = picked.hour;
                                        minute = picked.minute;
                                      });
                                    }
                                  },
                                  child: const Text('Change'),
                                ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                value: waitForIdle,
                                onChanged: (v) =>
                                    setDialogState(() => waitForIdle = v),
                              ),
                              const Text('Wait for Server Idle'),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'Steps (${steps.length})',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ctx.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          PopupMenuButton<PipelineStepType>(
                            onSelected: (type) {
                              setDialogState(() {
                                steps.add(
                                  PipelineStep(
                                    id: const Uuid().v4().substring(0, 8),
                                    type: type,
                                    label: type.label,
                                  ),
                                );
                              });
                            },
                            itemBuilder: (_) => PipelineStepType.values
                                .map(
                                  (t) => PopupMenuItem(
                                    value: t,
                                    child: Text('+ Add ${t.label}'),
                                  ),
                                )
                                .toList(),
                            child: OutlinedButton.icon(
                              onPressed: null,
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: const Text('Add Step'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Container(
                          decoration: NeumorphicTheme.recessedDecoration(
                            ctx,
                            radius: 10,
                          ),
                          child: ListView.builder(
                            padding: const EdgeInsets.all(8),
                            itemCount: steps.length,
                            itemBuilder: (_, i) {
                              final st = steps[i];
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 12,
                                  backgroundColor: ctx.primaryAccent.withValues(
                                    alpha: 0.15,
                                  ),
                                  child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: ctx.primaryAccent,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  '${st.label} (${st.type.label})',
                                  style: const TextStyle(fontSize: 13),
                                ),
                                subtitle: Wrap(
                                  spacing: 8,
                                  children: [
                                    FilterChip(
                                      label: const Text(
                                        'Dry Run',
                                        style: TextStyle(fontSize: 10.5),
                                      ),
                                      selected: st.dryRun,
                                      onSelected: (v) => setDialogState(() {
                                        steps[i] = st.copyWith(dryRun: v);
                                      }),
                                    ),
                                    FilterChip(
                                      label: const Text(
                                        'Stop on Error',
                                        style: TextStyle(fontSize: 10.5),
                                      ),
                                      selected: st.stopOnError,
                                      onSelected: (v) => setDialogState(() {
                                        steps[i] = st.copyWith(stopOnError: v);
                                      }),
                                    ),
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (i > 0)
                                      IconButton(
                                        icon: const Icon(
                                          Icons.arrow_upward,
                                          size: 16,
                                        ),
                                        onPressed: () => setDialogState(() {
                                          final item = steps.removeAt(i);
                                          steps.insert(i - 1, item);
                                        }),
                                      ),
                                    IconButton(
                                      icon: Icon(
                                        Icons.delete_outline,
                                        size: 17,
                                        color: ctx.errorColor,
                                      ),
                                      onPressed: () => setDialogState(
                                        () => steps.removeAt(i),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () {
                              if (nameCtrl.text.trim().isEmpty ||
                                  steps.isEmpty) {
                                return;
                              }
                              Navigator.of(ctx).pop(true);
                            },
                            child: const Text('Save Pipeline'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      final wf = await provider.savePipeline(
        PipelineWorkflow(
          id: existing?.id ?? '',
          profileId: existing?.profileId ?? '',
          name: nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
          steps: steps,
          scheduleEnabled: scheduleEnabled,
          scheduleHour: hour,
          scheduleMinute: minute,
          waitForServerIdle: waitForIdle,
        ),
      );
      setState(() => _selectedId = wf.id);
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WindowService().scheduleTitleUpdate('Multi-Step Pipelines');
    final provider = context.watch<PipelineProvider>();
    final workflows = provider.pipelines;
    final selected = workflows.isEmpty
        ? null
        : workflows.firstWhere(
            (w) => w.id == _selectedId,
            orElse: () => workflows.first,
          );

    return HelpShortcutWrapper(
      topicId: 'advanced_features',
      child: Scaffold(
        body: Container(
          decoration: AppDecorations.gradientBackground(context),
          child: Column(
            children: [
              _buildAppBar(context, provider),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            SizedBox(
                              width: 280,
                              child: _buildSidebar(
                                context,
                                provider,
                                workflows,
                                selected,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _buildDetailPane(
                                context,
                                provider,
                                selected,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const GlobalActivityDock(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, PipelineProvider provider) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: context.primaryAccent),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 4),
          Icon(Icons.account_tree_rounded, color: context.infoColor, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Automation Pipelines',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => NotificationSettingsDialog.show(context),
            icon: Icon(
              Icons.notifications_active_rounded,
              size: 16,
              color: context.primaryAccent,
            ),
            label: const Text('Alerts & Webhooks'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            key: const Key('pipeline_new_button'),
            onPressed: provider.isRunning
                ? null
                : () => _showCreateOrEditDialog(context, provider),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New Pipeline'),
          ),
          const SizedBox(width: 8),
          const HelpManualButton(topicId: 'advanced_features'),
          const SizedBox(width: 6),
          const ThemeToggleButton(),
        ],
      ),
    );
  }

  Widget _buildSidebar(
    BuildContext context,
    PipelineProvider provider,
    List<PipelineWorkflow> workflows,
    PipelineWorkflow? selected,
  ) {
    return Container(
      decoration: AppDecorations.glassCard(
        context: context,
        glowColor: context.infoColor,
      ),
      padding: const EdgeInsets.all(12),
      child: workflows.isEmpty
          ? Center(
              child: Text(
                'No pipelines yet.\nCreate one to chain Count, Copy, Transfer, Delete, or Duplicate Scan.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: context.textMuted),
              ),
            )
          : ListView.separated(
              itemCount: workflows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, idx) {
                final wf = workflows[idx];
                final isSelected = selected?.id == wf.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _selectedId = wf.id),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? context.primaryAccent.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? context.primaryAccent.withValues(alpha: 0.45)
                            : context.border.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          wf.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${wf.steps.length} steps${wf.scheduleEnabled ? ' • Scheduled' : ''}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildDetailPane(
    BuildContext context,
    PipelineProvider provider,
    PipelineWorkflow? selected,
  ) {
    if (selected == null) {
      return Container(
        decoration: NeumorphicTheme.recessedDecoration(context, radius: 12),
        child: Center(
          child: Text(
            'Select or create a pipeline to view steps and logs.',
            style: TextStyle(color: context.textMuted),
          ),
        ),
      );
    }

    return Column(
      children: [
        Container(
          decoration: AppDecorations.glassCard(
            context: context,
            glowColor: context.primaryAccent,
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selected.name,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        if (selected.description.isNotEmpty)
                          Text(
                            selected.description,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: provider.isRunning
                        ? null
                        : () => _showCreateOrEditDialog(
                            context,
                            provider,
                            existing: selected,
                          ),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: provider.isRunning
                        ? null
                        : () => provider.deletePipeline(selected.id),
                    icon: Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: context.errorColor,
                    ),
                    label: Text(
                      'Delete',
                      style: TextStyle(color: context.errorColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (provider.isRunning)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.errorColor,
                      ),
                      onPressed: provider.stop,
                      icon: const Icon(Icons.stop_rounded, size: 18),
                      label: const Text('Stop'),
                    )
                  else
                    ElevatedButton.icon(
                      key: const Key('pipeline_run_button'),
                      onPressed: () => provider.runPipeline(selected),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Run Pipeline'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (int i = 0; i < selected.steps.length; i++)
                    _StepStatusBadge(
                      index: i + 1,
                      step: selected.steps[i],
                      liveStatus: provider.activePipelineId == selected.id
                          ? provider.liveStepStatuses[i]
                          : null,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: LogConsolePanel(
            logs: provider.logs,
            onClear: provider.clearLogs,
            emptyMessage: 'Click Run Pipeline to execute steps sequentially.',
          ),
        ),
      ],
    );
  }
}

class _StepStatusBadge extends StatelessWidget {
  final int index;
  final PipelineStep step;
  final PipelineStepStatus? liveStatus;

  const _StepStatusBadge({
    required this.index,
    required this.step,
    this.liveStatus,
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (liveStatus) {
      PipelineStepStatus.running => context.primaryAccent,
      PipelineStepStatus.completed => context.successColor,
      PipelineStepStatus.failed => context.errorColor,
      PipelineStepStatus.stopped => context.warningColor,
      PipelineStepStatus.skipped => context.textMuted,
      _ => context.textSecondary,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$index. ${step.label}${step.dryRun ? ' (Dry)' : ''}',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
