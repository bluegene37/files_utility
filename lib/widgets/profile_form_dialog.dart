// Gene - Dec, 3, 2026: Modal dialog for creating, renaming, and pinning profiles.
import 'package:flutter/material.dart';

import '../models/app_profile.dart';
import '../theme/app_theme.dart';

class ProfileFormResult {
  final String name;
  final String description;
  final bool isPinned;

  const ProfileFormResult({
    required this.name,
    required this.description,
    required this.isPinned,
  });
}

Future<ProfileFormResult?> showProfileFormDialog(
  BuildContext context, {
  AppProfile? existing,
}) {
  return showDialog<ProfileFormResult>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => _ProfileFormDialog(existing: existing),
  );
}

class _ProfileFormDialog extends StatefulWidget {
  final AppProfile? existing;

  const _ProfileFormDialog({this.existing});

  @override
  State<_ProfileFormDialog> createState() => _ProfileFormDialogState();
}

class _ProfileFormDialogState extends State<_ProfileFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late bool _isPinned;
  String? _nameError;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _descController = TextEditingController(
      text: widget.existing?.description ?? '',
    );
    _isPinned = widget.existing?.isPinned ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() {
        _nameError = 'Profile name is required.';
      });
      return;
    }

    Navigator.of(context).pop(
      ProfileFormResult(
        name: trimmedName,
        description: _descController.text.trim(),
        isPinned: _isPinned,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: AppDecorations.dialogCard(context: context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: context.primaryAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _isEditing
                          ? Icons.edit_outlined
                          : Icons.person_add_alt_1_outlined,
                      color: context.primaryAccent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Edit Profile' : 'New Profile',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        Text(
                          _isEditing
                              ? 'Update name, description, or pin state.'
                              : 'Keep module settings and run history isolated.',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                key: const Key('profile_dialog_name_field'),
                controller: _nameController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                style: TextStyle(color: context.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Profile Name',
                  hintText: 'e.g., Nightly Backup, Server A',
                  errorText: _nameError,
                ),
                onChanged: (_) {
                  if (_nameError != null) {
                    setState(() {
                      _nameError = null;
                    });
                  }
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('profile_dialog_desc_field'),
                controller: _descController,
                textInputAction: TextInputAction.done,
                style: TextStyle(color: context.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Description (Optional)',
                  hintText: 'e.g., Daily copy of photos to external drive',
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: NeumorphicTheme.recessedDecoration(
                  context,
                  radius: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      _isPinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      size: 18,
                      color: _isPinned
                          ? context.primaryAccent
                          : context.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pin to top',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: context.textPrimary,
                            ),
                          ),
                          Text(
                            'Keep this profile at the top of the table',
                            style: TextStyle(
                              fontSize: 11,
                              color: context.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const Key('profile_dialog_pin_toggle'),
                      value: _isPinned,
                      onChanged: (value) {
                        setState(() {
                          _isPinned = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    key: const Key('profile_dialog_submit_btn'),
                    onPressed: _submit,
                    child: Text(_isEditing ? 'Save Changes' : 'Create Profile'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
