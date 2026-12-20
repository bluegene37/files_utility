// Gene - Dec, 3, 2026: Replace dropdown profile picker with Option A searchable scrollable table and modal actions
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../theme/app_theme.dart';
// import '../services/global_db_service.dart';
// import '../services/local_db_service.dart';
// import '../services/history_service.dart';
// import '../providers/transfer_files_provider.dart';
// import '../providers/copy_files_provider.dart';
// import '../providers/delete_files_provider.dart';
// import '../providers/count_files_provider.dart';
// import '../providers/history_provider.dart';
// import '../main.dart'; // To access MainAppWrapper
//
// class ProfileSelectionScreen extends StatefulWidget {
//   const ProfileSelectionScreen({super.key});
//
//   @override
//   State<ProfileSelectionScreen> createState() => _ProfileSelectionScreenState();
// }
//
// class _ProfileSelectionScreenState extends State<ProfileSelectionScreen> {
//   bool _isLoading = false;
//   String? _selectedProfileId;
//   final _nameController = TextEditingController();
//   final _descController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     final profiles = GlobalDbService().profiles;
//     if (profiles.isNotEmpty) {
//       _selectedProfileId = profiles.first.id;
//     }
//   }
//
//   @override
//   void dispose() {
//     _nameController.dispose();
//     _descController.dispose();
//     super.dispose();
//   }
//
//   Future<void> _continueWithProfile(String profileId) async {
//     setState(() {
//       _isLoading = true;
//     });
//
//     // Initialize local DB and History with the selected profile
//     await LocalDbService().init(profileId);
//     HistoryService().init(profileId);
//
//     if (mounted) {
//       context.read<TransferFilesProvider>().reloadSettings();
//       context.read<CopyFilesProvider>().reloadSettings();
//       context.read<DeleteFilesProvider>().reloadSettings();
//       context.read<CountFilesProvider>().reloadSettings();
//       context.read<HistoryProvider>().refreshHistory();
//
//       Navigator.of(context).pushReplacement(
//         MaterialPageRoute(builder: (context) => const MainAppWrapper()),
//       );
//     }
//   }
//
//   Future<void> _createNewProfile() async {
//     final name = _nameController.text.trim();
//     if (name.isEmpty) return;
//
//     final desc = _descController.text.trim();
//
//     setState(() {
//       _isLoading = true;
//     });
//
//     final newProfile = await GlobalDbService().createProfile(name, desc);
//
//     // Clear inputs
//     _nameController.clear();
//     _descController.clear();
//
//     await _continueWithProfile(newProfile.id);
//   }
//
//   Future<void> _deleteSelectedProfile() async {
//     if (_selectedProfileId == null) return;
//
//     final profiles = GlobalDbService().profiles;
//     if (profiles.length <= 1) return;
//
//     final profileToDelete = profiles.firstWhere(
//       (p) => p.id == _selectedProfileId,
//     );
//
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Delete Profile'),
//         content: Text(
//           'Are you sure you want to delete "${profileToDelete.name}"?\n\n'
//           'This will remove the profile and its saved settings. This action cannot be undone.',
//         ),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.of(context).pop(false),
//             child: const Text('Cancel'),
//           ),
//           ElevatedButton(
//             onPressed: () => Navigator.of(context).pop(true),
//             style: ElevatedButton.styleFrom(
//               backgroundColor: AppColors.error,
//               foregroundColor: Colors.white,
//             ),
//             child: const Text('Delete'),
//           ),
//         ],
//       ),
//     );
//
//     if (confirmed == true) {
//       await GlobalDbService().deleteProfile(_selectedProfileId!);
//       setState(() {
//         final remainingProfiles = GlobalDbService().profiles;
//         _selectedProfileId = remainingProfiles.isNotEmpty
//             ? remainingProfiles.first.id
//             : null;
//       });
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final profiles = GlobalDbService().profiles;
//
//     return Scaffold(
//       body: Container(
//         decoration: AppDecorations.gradientBackground(context),
//         child: Center(
//           child: SingleChildScrollView(
//             child: Padding(
//               padding: const EdgeInsets.all(24.0),
//               child: Column(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   //                   // App icon & Title
//                   //                   Container(
//                   //                     width: 80,
//                   //                     height: 80,
//                   //                     decoration: BoxDecoration(
//                   //                       borderRadius: BorderRadius.circular(20),
//                   //                       boxShadow: [
//                   //                         BoxShadow(
//                   //                           color: context.primaryAccent.withValues(alpha: 0.25),
//                   //                           blurRadius: 20,
//                   //                           spreadRadius: 2,
//                   //                         ),
//                   //                       ],
//                   //                     ),
//                   //                     child: ClipRRect(
//                   //                       borderRadius: BorderRadius.circular(20),
//                   //                       child: Image.asset(
//                   //                         'assets/images/app_icon.png',
//                   //                         fit: BoxFit.cover,
//                   //                       ),
//                   //                     ),
//                   //                   ),
//                   // Gene - Nov, 22, 2026: Wrapped ProfileSelectionScreen app icon in an embossed Neumorphic bezel.
//                   // App icon & Title
//                   Container(
//                     width: 88,
//                     height: 88,
//                     padding: const EdgeInsets.all(4),
//                     decoration: BoxDecoration(
//                       color: context.cardBg,
//                       borderRadius: BorderRadius.circular(22),
//                       border: NeumorphicTheme.rimBorder(context),
//                       boxShadow: NeumorphicTheme.raisedShadows(
//                         context,
//                         distance: 5.0,
//                         blur: 10.0,
//                       ),
//                     ),
//                     child: ClipRRect(
//                       borderRadius: BorderRadius.circular(18),
//                       child: Image.asset(
//                         'assets/images/app_icon.png',
//                         fit: BoxFit.cover,
//                       ),
//                     ),
//                   ),
//                   const SizedBox(height: 24),
//                   Text(
//                     'Select Run Session',
//                     style: TextStyle(
//                       fontSize: 24,
//                       fontWeight: FontWeight.bold,
//                       color: context.textPrimary,
//                     ),
//                   ),
//                   const SizedBox(height: 8),
//                   Text(
//                     'Choose a profile to keep settings and history isolated.',
//                     style: TextStyle(
//                       fontSize: 14,
//                       color: context.textSecondary,
//                     ),
//                     textAlign: TextAlign.center,
//                   ),
//                   const SizedBox(height: 32),
//
//                   // Profile Selection Card
//                   Container(
//                     width: 400,
//                     padding: const EdgeInsets.all(24),
//                     decoration: AppDecorations.glassCard(context: context),
//                     child: _isLoading
//                         ? Center(
//                             child: CircularProgressIndicator(
//                               valueColor: AlwaysStoppedAnimation<Color>(
//                                 context.primaryAccent,
//                               ),
//                             ),
//                           )
//                         : Column(
//                             crossAxisAlignment: CrossAxisAlignment.stretch,
//                             children: [
//                               Text(
//                                 'Existing Profiles',
//                                 style: TextStyle(
//                                   fontSize: 16,
//                                   fontWeight: FontWeight.w600,
//                                   color: context.textPrimary,
//                                 ),
//                               ),
//                               const SizedBox(height: 12),
//                               InputDecorator(
//                                 decoration: const InputDecoration(
//                                   labelText: 'Select Profile',
//                                 ),
//                                 child: DropdownButtonHideUnderline(
//                                   child: DropdownButton<String>(
//                                     value: _selectedProfileId,
//                                     isExpanded: true,
//                                     itemHeight: 68,
//                                     dropdownColor: context.cardBg,
//                                     items: profiles.map((p) {
//                                       return DropdownMenuItem<String>(
//                                         value: p.id,
//                                         child: Column(
//                                           crossAxisAlignment:
//                                               CrossAxisAlignment.start,
//                                           mainAxisSize: MainAxisSize.min,
//                                           children: [
//                                             Text(
//                                               p.name,
//                                               style: TextStyle(
//                                                 color: context.textPrimary,
//                                               ),
//                                             ),
//                                             if (p.description.isNotEmpty)
//                                               Text(
//                                                 p.description,
//                                                 style: TextStyle(
//                                                   fontSize: 11,
//                                                   color: context.textMuted,
//                                                 ),
//                                                 maxLines: 1,
//                                                 overflow: TextOverflow.ellipsis,
//                                               ),
//                                           ],
//                                         ),
//                                       );
//                                     }).toList(),
//                                     onChanged: (val) {
//                                       if (val != null) {
//                                         setState(() {
//                                           _selectedProfileId = val;
//                                         });
//                                       }
//                                     },
//                                   ),
//                                 ),
//                               ),
//                               const SizedBox(height: 16),
//                               Row(
//                                 children: [
//                                   Expanded(
//                                     child: ElevatedButton(
//                                       onPressed: _selectedProfileId == null
//                                           ? null
//                                           : () => _continueWithProfile(
//                                               _selectedProfileId!,
//                                             ),
//                                       child: const Text(
//                                         'Continue with Selected',
//                                       ),
//                                     ),
//                                   ),
//                                   const SizedBox(width: 8),
//                                   //                                   Tooltip(
//                                   //                                     message: profiles.length <= 1
//                                   //                                         ? 'Cannot delete the last profile'
//                                   //                                         : 'Delete selected profile',
//                                   //                                     child: IconButton(
//                                   //                                       onPressed:
//                                   //                                           profiles.length <= 1 ||
//                                   //                                               _selectedProfileId == null
//                                   //                                           ? null
//                                   //                                           : _deleteSelectedProfile,
//                                   //                                       icon: Icon(
//                                   //                                         Icons.delete_outline,
//                                   //                                         color:
//                                   //                                             profiles.length <= 1 ||
//                                   //                                                 _selectedProfileId == null
//                                   //                                             ? context.textMuted
//                                   //                                             : AppColors.error,
//                                   //                                       ),
//                                   //                                       style: IconButton.styleFrom(
//                                   //                                         backgroundColor:
//                                   //                                             profiles.length <= 1 ||
//                                   //                                                 _selectedProfileId == null
//                                   //                                             ? Colors.transparent
//                                   //                                             : AppColors.error.withValues(
//                                   //                                                 alpha: 0.1,
//                                   //                                               ),
//                                   //                                         shape: RoundedRectangleBorder(
//                                   //                                           borderRadius: BorderRadius.circular(
//                                   //                                             10,
//                                   //                                           ),
//                                   //                                           side: BorderSide(
//                                   //                                             color:
//                                   //                                                 profiles.length <= 1 ||
//                                   //                                                     _selectedProfileId == null
//                                   //                                                 ? context.border
//                                   //                                                 : AppColors.error.withValues(
//                                   //                                                     alpha: 0.3,
//                                   //                                                   ),
//                                   //                                           ),
//                                   //                                         ),
//                                   //                                       ),
//                                   //                                     ),
//                                   //                                   ),
//                                   // Gene - Nov, 22, 2026: Styled profile delete button with soft Neumorphic elevation when enabled and theme-aware errorColor.
//                                   Tooltip(
//                                     message: profiles.length <= 1
//                                         ? 'Cannot delete the last profile'
//                                         : 'Delete selected profile',
//                                     child: Container(
//                                       decoration: BoxDecoration(
//                                         color:
//                                             profiles.length <= 1 ||
//                                                 _selectedProfileId == null
//                                             ? Colors.transparent
//                                             : context.cardBg,
//                                         borderRadius: BorderRadius.circular(10),
//                                         border: Border.all(
//                                           color:
//                                               profiles.length <= 1 ||
//                                                   _selectedProfileId == null
//                                               ? context.border
//                                               : context.errorColor.withValues(
//                                                   alpha: 0.35,
//                                                 ),
//                                         ),
//                                         boxShadow:
//                                             profiles.length <= 1 ||
//                                                 _selectedProfileId == null
//                                             ? null
//                                             : NeumorphicTheme.softShadows(
//                                                 context,
//                                                 distance: 2.0,
//                                                 blur: 4.0,
//                                               ),
//                                       ),
//                                       child: IconButton(
//                                         onPressed:
//                                             profiles.length <= 1 ||
//                                                 _selectedProfileId == null
//                                             ? null
//                                             : _deleteSelectedProfile,
//                                         icon: Icon(
//                                           Icons.delete_outline,
//                                           color:
//                                               profiles.length <= 1 ||
//                                                   _selectedProfileId == null
//                                               ? context.textMuted
//                                               : context.errorColor,
//                                         ),
//                                       ),
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                               const SizedBox(height: 24),
//                               Row(
//                                 children: [
//                                   Expanded(
//                                     child: Divider(color: context.border),
//                                   ),
//                                   Padding(
//                                     padding: const EdgeInsets.symmetric(
//                                       horizontal: 12,
//                                     ),
//                                     child: Text(
//                                       'OR',
//                                       style: TextStyle(
//                                         color: context.textMuted,
//                                         fontSize: 12,
//                                       ),
//                                     ),
//                                   ),
//                                   Expanded(
//                                     child: Divider(color: context.border),
//                                   ),
//                                 ],
//                               ),
//                               const SizedBox(height: 24),
//                               Text(
//                                 'Create New Profile',
//                                 style: TextStyle(
//                                   fontSize: 16,
//                                   fontWeight: FontWeight.w600,
//                                   color: context.textPrimary,
//                                 ),
//                               ),
//                               const SizedBox(height: 12),
//                               TextField(
//                                 controller: _nameController,
//                                 decoration: const InputDecoration(
//                                   labelText: 'Profile Name',
//                                   hintText: 'e.g., Nightly Backup, Server A',
//                                 ),
//                                 style: TextStyle(color: context.textPrimary),
//                               ),
//                               const SizedBox(height: 12),
//                               TextField(
//                                 controller: _descController,
//                                 decoration: const InputDecoration(
//                                   labelText: 'Description (Optional)',
//                                   hintText:
//                                       'e.g., Daily copy of photos to external drive',
//                                 ),
//                                 style: TextStyle(color: context.textPrimary),
//                               ),
//                               const SizedBox(height: 16),
//                               OutlinedButton.icon(
//                                 onPressed: () {
//                                   if (_nameController.text.trim().isNotEmpty) {
//                                     _createNewProfile();
//                                   }
//                                 },
//                                 icon: const Icon(Icons.add, size: 18),
//                                 label: const Text('Create & Continue'),
//                               ),
//                             ],
//                           ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../models/app_profile.dart';
// Gene - Dec, 20, 2026: Comment out unused provider imports after dropping redundant reloadSettings() calls.
// import '../providers/copy_files_provider.dart';
// import '../providers/count_files_provider.dart';
// import '../providers/delete_files_provider.dart';
// import '../providers/ftp_files_provider.dart';
import '../providers/history_provider.dart';
// import '../providers/transfer_files_provider.dart';
import '../services/global_db_service.dart';
import '../services/history_service.dart';
import '../services/local_db_service.dart';
import '../services/profile_bundle_service.dart';
import '../theme/app_theme.dart';
import '../widgets/profile_form_dialog.dart';

enum ProfileSortMode {
  recentlyUsed('Recently Used'),
  nameAsc('Name (A-Z)'),
  nameDesc('Name (Z-A)');

  final String label;
  const ProfileSortMode(this.label);
}

class ProfileSelectionScreen extends StatefulWidget {
  const ProfileSelectionScreen({super.key});

  @override
  State<ProfileSelectionScreen> createState() => _ProfileSelectionScreenState();
}

class _ProfileSelectionScreenState extends State<ProfileSelectionScreen> {
  bool _isLoading = false;
  bool _userPickedProfile = false;
  String? _selectedProfileId;
  ProfileSortMode _sortMode = ProfileSortMode.recentlyUsed;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _tableScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    GlobalDbService().addListener(_onProfilesChanged);
    _searchController.addListener(_onSearchChanged);

    final profiles = GlobalDbService().profiles;
    if (profiles.isNotEmpty) {
      _selectedProfileId = profiles.first.id;
    }
    _initSelectedProfile();
  }

  Future<void> _initSelectedProfile() async {
    await GlobalDbService().init();
    final lastId = await GlobalDbService().getLastUsedProfileId();
    if (!mounted || _userPickedProfile) return;
    final profiles = GlobalDbService().profiles;
    setState(() {
      if (lastId != null && profiles.any((p) => p.id == lastId)) {
        _selectedProfileId = lastId;
      } else if (profiles.isNotEmpty) {
        _selectedProfileId = profiles.first.id;
      }
    });
  }

  void _onProfilesChanged() {
    if (!mounted) return;
    final profiles = GlobalDbService().profiles;
    setState(() {
      if (_selectedProfileId == null ||
          !profiles.any((p) => p.id == _selectedProfileId)) {
        _selectedProfileId = profiles.isNotEmpty ? profiles.first.id : null;
      }
    });
  }

  void _onSearchChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    GlobalDbService().removeListener(_onProfilesChanged);
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _tableScrollController.dispose();
    super.dispose();
  }

  T? _tryRead<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  Future<void> _continueWithProfile(String profileId) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
    });

    await GlobalDbService().markProfileUsed(profileId);
    await LocalDbService().init(profileId);
    HistoryService().init(profileId);

    if (!mounted) return;

    // Gene - Dec, 20, 2026: LocalDbService().init() notifies all 5 providers already, so skip duplicate reloads.
    // _tryRead<TransferFilesProvider>(context)?.reloadSettings();
    // _tryRead<CopyFilesProvider>(context)?.reloadSettings();
    // _tryRead<DeleteFilesProvider>(context)?.reloadSettings();
    // _tryRead<CountFilesProvider>(context)?.reloadSettings();
    // _tryRead<FtpFilesProvider>(context)?.reloadSettings();
    _tryRead<HistoryProvider>(context)?.refreshHistory();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const MainAppWrapper()),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? context.errorColor : context.successColor,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _handleCreateNewProfile() async {
    final result = await showProfileFormDialog(context);
    if (result == null || !mounted) return;

    try {
      final created = await GlobalDbService().createProfile(
        result.name,
        result.description,
        isPinned: result.isPinned,
      );
      if (!mounted) return;
      setState(() {
        _userPickedProfile = true;
        _selectedProfileId = created.id;
      });
      _showSnackBar('Created profile "${created.name}".');
    } catch (e) {
      _showSnackBar('Failed to create profile: $e', isError: true);
    }
  }

  Future<void> _handleEditProfile(AppProfile profile) async {
    final result = await showProfileFormDialog(context, existing: profile);
    if (result == null || !mounted) return;

    try {
      final updated = await GlobalDbService().updateProfile(
        profile.id,
        name: result.name,
        description: result.description,
        isPinned: result.isPinned,
      );
      if (!mounted) return;
      _showSnackBar('Updated profile "${updated.name}".');
    } catch (e) {
      _showSnackBar('Failed to update profile: $e', isError: true);
    }
  }

  Future<void> _handleTogglePin(AppProfile profile) async {
    try {
      await GlobalDbService().togglePin(profile.id);
    } catch (e) {
      _showSnackBar('Failed to update pin: $e', isError: true);
    }
  }

  Future<void> _handleDuplicateProfile(AppProfile profile) async {
    try {
      final copy = await GlobalDbService().duplicateProfile(profile.id);
      if (!mounted) return;
      setState(() {
        _userPickedProfile = true;
        _selectedProfileId = copy.id;
      });
      _showSnackBar('Duplicated "${profile.name}" as "${copy.name}".');
    } catch (e) {
      _showSnackBar('Failed to duplicate profile: $e', isError: true);
    }
  }

  Future<void> _handleExportProfile(AppProfile profile) async {
    try {
      final message = await ProfileBundleService().exportProfileToDisk(profile);
      if (message != null) {
        _showSnackBar(message);
      }
    } catch (e) {
      _showSnackBar('Failed to export profile: $e', isError: true);
    }
  }

  Future<void> _handleImportIntoProfile(AppProfile profile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Import Into "${profile.name}"'),
        content: Text(
          'Import a profile bundle JSON into "${profile.name}"?\n\n'
          'This replaces only "${profile.name}" saved settings (Transfer, Copy, Delete, Count, and FTP). '
          'Other profiles are untouched, and FTP passwords are never overwritten from bundle files.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Choose File'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final result = await ProfileBundleService().importFromDiskIntoProfile(
        profile.id,
      );
      if (result == null || !mounted) return;
      setState(() {
        _userPickedProfile = true;
        _selectedProfileId = profile.id;
      });
      _showSnackBar(result.message);
    } catch (e) {
      _showSnackBar(
        'Failed to import into "${profile.name}": $e',
        isError: true,
      );
    }
  }

  Future<void> _handleImportAsNewProfile() async {
    try {
      final result = await ProfileBundleService().importFromDiskAsNewProfile();
      if (result == null || !mounted) return;
      setState(() {
        _userPickedProfile = true;
        _selectedProfileId = result.profile.id;
      });
      _showSnackBar(result.message);
    } catch (e) {
      _showSnackBar('Failed to import profile: $e', isError: true);
    }
  }

  Future<void> _handleDeleteProfile(AppProfile profile) async {
    final profiles = GlobalDbService().profiles;
    if (profiles.length <= 1) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Profile'),
        content: Text(
          'Are you sure you want to delete "${profile.name}"?\n\n'
          'This removes the profile and its saved settings. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.errorColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await GlobalDbService().deleteProfile(profile.id);
      if (!mounted) return;
      final remaining = GlobalDbService().profiles;
      setState(() {
        if (_selectedProfileId == profile.id ||
            !remaining.any((p) => p.id == _selectedProfileId)) {
          _selectedProfileId = remaining.isNotEmpty ? remaining.first.id : null;
        }
      });
      _showSnackBar('Deleted profile "${profile.name}".');
    }
  }

  List<AppProfile> _filteredAndSortedProfiles(List<AppProfile> source) {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? List<AppProfile>.from(source)
        : source.where((p) {
            return p.name.toLowerCase().contains(query) ||
                p.description.toLowerCase().contains(query);
          }).toList();

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      switch (_sortMode) {
        case ProfileSortMode.recentlyUsed:
          final aUsed = a.lastUsedAt;
          final bUsed = b.lastUsedAt;
          if (aUsed != null || bUsed != null) {
            if (aUsed == null) return 1;
            if (bUsed == null) return -1;
            final cmp = bUsed.compareTo(aUsed);
            if (cmp != 0) return cmp;
          }
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case ProfileSortMode.nameAsc:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case ProfileSortMode.nameDesc:
          return b.name.toLowerCase().compareTo(a.name.toLowerCase());
      }
    });

    return filtered;
  }

  String _formatLastUsed(DateTime? lastUsedAt) {
    if (lastUsedAt == null) return 'Never';
    final local = lastUsedAt.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d, y').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final allProfiles = GlobalDbService().profiles;
    final visibleProfiles = _filteredAndSortedProfiles(allProfiles);
    final selectedProfile = allProfiles.isEmpty
        ? null
        : allProfiles.firstWhere(
            (p) => p.id == _selectedProfileId,
            orElse: () => allProfiles.first,
          );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): () {
          final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
          if (isCurrentRoute &&
              !_searchFocusNode.hasFocus &&
              !_isLoading &&
              selectedProfile != null) {
            _continueWithProfile(selectedProfile.id);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Container(
            decoration: AppDecorations.gradientBackground(context),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tableBodyHeight = (constraints.maxHeight - 320).clamp(
                    200.0,
                    390.0,
                  );

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 920),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildCompactHeader(context),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: AppDecorations.glassCard(
                                context: context,
                              ),
                              child: _isLoading
                                  ? SizedBox(
                                      height: tableBodyHeight + 130,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                context.primaryAccent,
                                              ),
                                        ),
                                      ),
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _buildToolbar(context),
                                        const SizedBox(height: 14),
                                        _buildProfilesTable(
                                          context,
                                          allProfiles: allProfiles,
                                          visibleProfiles: visibleProfiles,
                                          selectedId: selectedProfile?.id,
                                          bodyHeight: tableBodyHeight,
                                        ),
                                        const SizedBox(height: 14),
                                        _buildFooter(
                                          context,
                                          shownCount: visibleProfiles.length,
                                          totalCount: allProfiles.length,
                                          selectedProfile: selectedProfile,
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactHeader(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(15),
            border: NeumorphicTheme.rimBorder(context),
            boxShadow: NeumorphicTheme.raisedShadows(
              context,
              distance: 4.0,
              blur: 8.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/images/app_icon.png', fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Run Session',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Choose a profile to keep settings and history isolated.',
                style: TextStyle(fontSize: 13, color: context.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final searchField = TextField(
          key: const Key('profile_search_field'),
          controller: _searchController,
          focusNode: _searchFocusNode,
          style: TextStyle(color: context.textPrimary, fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Search profiles by name or description...',
            prefixIcon: Icon(Icons.search, size: 18, color: context.textMuted),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    key: const Key('profile_search_clear_btn'),
                    tooltip: 'Clear search',
                    icon: Icon(Icons.close, size: 16, color: context.textMuted),
                    onPressed: () {
                      _searchController.clear();
                    },
                  ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
        );

        final sortDropdown = Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: NeumorphicTheme.recessedDecoration(context, radius: 10),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<ProfileSortMode>(
              key: const Key('profile_sort_dropdown'),
              value: _sortMode,
              dropdownColor: context.cardBg,
              style: TextStyle(color: context.textPrimary, fontSize: 12),
              icon: Icon(
                Icons.sort_rounded,
                size: 16,
                color: context.textMuted,
              ),
              items: ProfileSortMode.values
                  .map(
                    (mode) => DropdownMenuItem<ProfileSortMode>(
                      value: mode,
                      child: Text(mode.label),
                    ),
                  )
                  .toList(),
              onChanged: (mode) {
                if (mode != null) {
                  setState(() {
                    _sortMode = mode;
                  });
                }
              },
            ),
          ),
        );

        final importBtn = OutlinedButton.icon(
          key: const Key('profile_import_new_btn'),
          onPressed: _handleImportAsNewProfile,
          icon: const Icon(Icons.file_upload_outlined, size: 17),
          label: const Text('Import Profile'),
        );

        final newBtn = ElevatedButton.icon(
          key: const Key('profile_create_new_btn'),
          onPressed: _handleCreateNewProfile,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('New Profile'),
        );

        if (constraints.maxWidth < 680) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchField,
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                children: [sortDropdown, importBtn, newBtn],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: searchField),
            const SizedBox(width: 10),
            sortDropdown,
            const SizedBox(width: 10),
            importBtn,
            const SizedBox(width: 10),
            newBtn,
          ],
        );
      },
    );
  }

  Widget _buildProfilesTable(
    BuildContext context, {
    required List<AppProfile> allProfiles,
    required List<AppProfile> visibleProfiles,
    required String? selectedId,
    required double bodyHeight,
  }) {
    return Container(
      decoration: NeumorphicTheme.recessedDecoration(context, radius: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: context.tableHeaderBg,
              border: Border(
                bottom: BorderSide(color: context.border, width: 1),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 38,
                  child: Center(
                    child: Icon(
                      Icons.push_pin_outlined,
                      size: 14,
                      color: context.textMuted,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'PROFILE NAME',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: context.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'DESCRIPTION',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: context.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                SizedBox(
                  width: 108,
                  child: Text(
                    'LAST USED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: context.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                SizedBox(
                  width: 148,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'ACTIONS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: context.textMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: bodyHeight,
            child: visibleProfiles.isEmpty
                ? _buildEmptySearchState(context)
                : Scrollbar(
                    controller: _tableScrollController,
                    thumbVisibility: true,
                    child: ListView.separated(
                      key: const Key('profile_table_list'),
                      controller: _tableScrollController,
                      itemCount: visibleProfiles.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        thickness: 1,
                        color: context.border.withValues(alpha: 0.55),
                      ),
                      itemBuilder: (context, index) {
                        final profile = visibleProfiles[index];
                        final isSelected = profile.id == selectedId;
                        return _buildProfileRow(
                          context,
                          profile: profile,
                          isSelected: isSelected,
                          canDelete: allProfiles.length > 1,
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySearchState(BuildContext context) {
    final hasQuery = _searchController.text.trim().isNotEmpty;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 32, color: context.textMuted),
          const SizedBox(height: 8),
          Text(
            hasQuery
                ? 'No profiles match "${_searchController.text.trim()}".'
                : 'No profiles found.',
            style: TextStyle(fontSize: 13, color: context.textSecondary),
          ),
          if (hasQuery) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => _searchController.clear(),
              child: const Text('Clear Search'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileRow(
    BuildContext context, {
    required AppProfile profile,
    required bool isSelected,
    required bool canDelete,
  }) {
    final rowBg = isSelected
        ? context.primaryAccent.withValues(alpha: 0.14)
        : Colors.transparent;

    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: rowBg,
        border: Border(
          left: BorderSide(
            color: isSelected ? context.primaryAccent : Colors.transparent,
            width: 3,
          ),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: IconButton(
              key: Key('profile_pin_${profile.id}'),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(32, 32),
                fixedSize: const Size(32, 32),
                padding: EdgeInsets.zero,
              ),
              tooltip: profile.isPinned
                  ? 'Unpin profile'
                  : 'Pin profile to top',
              icon: Icon(
                profile.isPinned
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                size: 16,
                color: profile.isPinned
                    ? context.primaryAccent
                    : context.textMuted,
              ),
              onPressed: () => _handleTogglePin(profile),
            ),
          ),
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('profile_row_${profile.id}'),
                onTap: () {
                  setState(() {
                    _userPickedProfile = true;
                    _selectedProfileId = profile.id;
                  });
                },
                onDoubleTap: () => _continueWithProfile(profile.id),
                hoverColor: context.surfaceHover.withValues(alpha: 0.45),
                child: SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                profile.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: context.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (profile.id == 'default') ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: context.primaryAccent.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: context.primaryAccent.withValues(
                                      alpha: 0.3,
                                    ),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  'Default',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: context.primaryAccent,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Tooltip(
                            message: profile.description.isEmpty
                                ? 'No description'
                                : profile.description,
                            child: Text(
                              profile.description.isEmpty
                                  ? '-'
                                  : profile.description,
                              style: TextStyle(
                                fontSize: 12,
                                color: profile.description.isEmpty
                                    ? context.textMuted
                                    : context.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 108,
                        child: Text(
                          _formatLastUsed(profile.lastUsedAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 148,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  key: Key('profile_edit_${profile.id}'),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(32, 32),
                    fixedSize: const Size(32, 32),
                    padding: EdgeInsets.zero,
                  ),
                  tooltip: 'Rename or edit profile',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: context.textSecondary,
                  ),
                  onPressed: () => _handleEditProfile(profile),
                ),
                const SizedBox(width: 2),
                IconButton(
                  key: Key('profile_export_${profile.id}'),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(32, 32),
                    fixedSize: const Size(32, 32),
                    padding: EdgeInsets.zero,
                  ),
                  tooltip: 'Export profile (.json)',
                  icon: Icon(
                    Icons.file_download_outlined,
                    size: 17,
                    color: context.textSecondary,
                  ),
                  onPressed: () => _handleExportProfile(profile),
                ),
                const SizedBox(width: 2),
                IconButton(
                  key: Key('profile_import_${profile.id}'),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(32, 32),
                    fixedSize: const Size(32, 32),
                    padding: EdgeInsets.zero,
                  ),
                  tooltip: 'Import settings into this profile (.json)',
                  icon: Icon(
                    Icons.file_upload_outlined,
                    size: 17,
                    color: context.textSecondary,
                  ),
                  onPressed: () => _handleImportIntoProfile(profile),
                ),
                const SizedBox(width: 2),
                PopupMenuButton<String>(
                  key: Key('profile_more_${profile.id}'),
                  padding: EdgeInsets.zero,
                  tooltip: 'More actions',
                  color: context.cardBg,
                  onSelected: (action) {
                    if (action == 'duplicate') {
                      _handleDuplicateProfile(profile);
                    } else if (action == 'pin') {
                      _handleTogglePin(profile);
                    } else if (action == 'delete') {
                      _handleDeleteProfile(profile);
                    }
                  },
                  itemBuilder: (menuContext) => [
                    const PopupMenuItem<String>(
                      value: 'duplicate',
                      child: Row(
                        children: [
                          Icon(Icons.copy_all_outlined, size: 17),
                          SizedBox(width: 8),
                          Flexible(child: Text('Duplicate Profile')),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'pin',
                      child: Row(
                        children: [
                          Icon(
                            profile.isPinned
                                ? Icons.push_pin_outlined
                                : Icons.push_pin_rounded,
                            size: 17,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              profile.isPinned ? 'Unpin' : 'Pin to Top',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      value: 'delete',
                      enabled: canDelete,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 17,
                            color: canDelete
                                ? context.errorColor
                                : context.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Delete Profile',
                              style: TextStyle(
                                color: canDelete
                                    ? context.errorColor
                                    : context.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Center(
                      child: Icon(
                        Icons.more_vert,
                        size: 18,
                        color: context.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context, {
    required int shownCount,
    required int totalCount,
    required AppProfile? selectedProfile,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Showing $shownCount of $totalCount profile(s)  |  Double-click a row or press Enter to open',
            style: TextStyle(fontSize: 12, color: context.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: ElevatedButton.icon(
            key: const Key('profile_continue_btn'),
            onPressed: selectedProfile == null
                ? null
                : () => _continueWithProfile(selectedProfile.id),
            icon: const Icon(Icons.login_rounded, size: 18),
            label: Text(
              selectedProfile == null
                  ? 'Continue'
                  : 'Continue with "${selectedProfile.name}"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}
