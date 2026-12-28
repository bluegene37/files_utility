// Gene - Dec, 28, 2026: Reusable searchable and severity-filterable log console with copy and Retry Failed action.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

enum LogSeverityFilter { all, errors, warnings }

class LogConsolePanel extends StatefulWidget {
  final List<String> logs;
  final VoidCallback? onClear;
  final int failedCount;
  final VoidCallback? onRetryFailed;
  final String emptyMessage;

  const LogConsolePanel({
    super.key,
    required this.logs,
    this.onClear,
    this.failedCount = 0,
    this.onRetryFailed,
    this.emptyMessage = 'Ready. Output logs will appear here.',
  });

  @override
  State<LogConsolePanel> createState() => _LogConsolePanelState();
}

class _LogConsolePanelState extends State<LogConsolePanel> {
  final TextEditingController _searchController = TextEditingController();
  LogSeverityFilter _filter = LogSeverityFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> _filteredLogs() {
    final q = _query.trim().toLowerCase();
    return widget.logs.where((line) {
      if (_filter == LogSeverityFilter.errors) {
        final low = line.toLowerCase();
        if (!line.contains('✗') &&
            !low.contains('error') &&
            !low.contains('failed')) {
          return false;
        }
      } else if (_filter == LogSeverityFilter.warnings) {
        final low = line.toLowerCase();
        if (!line.contains('⚠') &&
            !low.contains('warn') &&
            !low.contains('skip')) {
          return false;
        }
      }
      if (q.isNotEmpty && !line.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filteredLogs();
    return Container(
      decoration: NeumorphicTheme.recessedDecoration(context, radius: 12),
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _query = v),
                    style: TextStyle(fontSize: 12, color: context.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Search logs...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 16),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.clear, size: 14),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'All',
                selected: _filter == LogSeverityFilter.all,
                onTap: () => setState(() => _filter = LogSeverityFilter.all),
              ),
              const SizedBox(width: 4),
              _FilterChip(
                label: 'Errors',
                selected: _filter == LogSeverityFilter.errors,
                accent: context.errorColor,
                onTap: () => setState(() => _filter = LogSeverityFilter.errors),
              ),
              const SizedBox(width: 4),
              _FilterChip(
                label: 'Warnings',
                selected: _filter == LogSeverityFilter.warnings,
                accent: context.warningColor,
                onTap: () =>
                    setState(() => _filter = LogSeverityFilter.warnings),
              ),
              if (widget.failedCount > 0 && widget.onRetryFailed != null) ...[
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: widget.onRetryFailed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.warningColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.replay_rounded, size: 15),
                  label: Text(
                    'Retry Failed (${widget.failedCount})',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Copy visible logs',
                icon: Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: context.textSecondary,
                ),
                onPressed: visible.isEmpty
                    ? null
                    : () async {
                        await Clipboard.setData(
                          ClipboardData(text: visible.join('\n')),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Copied ${visible.length} log lines'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
              ),
              if (widget.onClear != null)
                IconButton(
                  tooltip: 'Clear logs',
                  icon: Icon(
                    Icons.delete_sweep_rounded,
                    size: 17,
                    color: context.textSecondary,
                  ),
                  onPressed: widget.logs.isEmpty ? null : widget.onClear,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Text(
                      widget.emptyMessage,
                      style: TextStyle(fontSize: 12, color: context.textMuted),
                    ),
                  )
                : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (context, idx) {
                      final line = visible[idx];
                      final color = line.contains('✗')
                          ? context.errorColor
                          : line.contains('⚠')
                          ? context.warningColor
                          : line.contains('✓')
                          ? context.successColor
                          : context.textPrimary;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                        child: SelectableText(
                          line,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            color: color,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? accent;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ?? context.primaryAccent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.5)
                : context.border.withValues(alpha: 0.4),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? color : context.textSecondary,
          ),
        ),
      ),
    );
  }
}
