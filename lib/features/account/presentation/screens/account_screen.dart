import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/accessibility/accessibility_preferences.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/account_data_export_service.dart';
import '../widgets/profile_detail_modal.dart';
import 'edit_profile_screen.dart';

/// Cosmic Purple Account tab wired to [ProfileDetailModal],
/// [EditProfileScreen], and sign-out actions.
class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    this.displayName,
    this.email,
    this.onSignOut,
    this.onSignOutAsync,
    this.notesCount = 12,
    this.decksCount = 4,
    this.learnedCount = 28,
    this.showBackground = true,
  });

  final String? displayName;
  final String? email;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onSignOutAsync;
  final int notesCount;
  final int decksCount;
  final int learnedCount;
  final bool showBackground;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  String? _editedDisplayName;
  bool _isDeletingAccount = false;
  bool _isExportingData = false;

  User? get _currentUser =>
      Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

  String get _resolvedName {
    if (_editedDisplayName != null && _editedDisplayName!.trim().isNotEmpty) {
      return _editedDisplayName!.trim();
    }
    if (widget.displayName != null && widget.displayName!.trim().isNotEmpty) {
      return widget.displayName!.trim();
    }
    final String? firebaseName = _currentUser?.displayName?.trim();
    if (firebaseName != null && firebaseName.isNotEmpty) {
      return firebaseName;
    }
    return 'User Name';
  }

  String get _resolvedEmail {
    if (widget.email != null && widget.email!.trim().isNotEmpty) {
      return widget.email!.trim();
    }
    final String? firebaseEmail = _currentUser?.email?.trim();
    if (firebaseEmail != null && firebaseEmail.isNotEmpty) {
      return firebaseEmail;
    }
    return 'student@email.com';
  }

  Future<void> _signOut() async {
    final bool? confirmed = await showCosmicConfirmDialog(
      context,
      title: 'Sign out?',
      message: 'You can sign back in at any time.',
      confirmLabel: 'Sign Out',
      isDestructive: false,
    );
    if (!mounted || confirmed != true) return;
    if (widget.onSignOutAsync != null) {
      await widget.onSignOutAsync!();
      return;
    }
    if (widget.onSignOut != null) {
      widget.onSignOut!();
      return;
    }
    if (Firebase.apps.isNotEmpty) {
      await AuthRepository().signOut();
    }
  }

  Future<void> _openAccessibilitySettings() async {
    final AccessibilityPreferences preferences =
        AccessibilityPreferences.instance;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Accessibility',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text('Text size · ${(preferences.textScale * 100).round()}%'),
                  Slider(
                    value: preferences.textScale,
                    min: 0.9,
                    max: 1.6,
                    divisions: 7,
                    label: '${(preferences.textScale * 100).round()}%',
                    onChanged: (double value) async {
                      await preferences.setTextScale(value);
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('High contrast'),
                    subtitle: const Text(
                      'Enable high-contrast accessibility behavior.',
                    ),
                    value: preferences.highContrast,
                    onChanged: (bool value) async {
                      await preferences.setHighContrast(value);
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Reduce motion'),
                    subtitle: const Text(
                      'Reduce non-essential app animations.',
                    ),
                    value: preferences.reducedMotion,
                    onChanged: (bool value) async {
                      await preferences.setReducedMotion(value);
                      setSheetState(() {});
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _exportData() async {
    if (_isExportingData) return;
    final AccountExportFormat? format = await showDialog<AccountExportFormat>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Export your Owli data'),
        content: const Text(
          'Choose a format for your profile, notes, subjects, decks, cards, and study history.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(AccountExportFormat.csv),
            child: const Text('CSV'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(AccountExportFormat.json),
            child: const Text('JSON'),
          ),
        ],
      ),
    );
    if (!mounted || format == null) return;

    setState(() => _isExportingData = true);
    try {
      final bool saved = await AccountDataExportService().export(format);
      if (mounted && saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data export saved.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export data: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingData = false);
    }
  }

  Future<void> _deleteAccount() async {
    final User? user = _currentUser;
    if (user == null || _isDeletingAccount) return;
    final List<String> providerIds = user.providerData
        .map((UserInfo provider) => provider.providerId)
        .where((String providerId) =>
            !<String>{'phone', 'firebase', 'anonymous'}.contains(providerId))
        .toSet()
        .toList(growable: false);
    if (providerIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This sign-in provider cannot reauthenticate inside the app yet.'),
        ),
      );
      return;
    }

    final String? providerId = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'This permanently deletes your Owli data. Reauthenticate with a linked sign-in provider to confirm.',
            ),
            const SizedBox(height: 14),
            ...providerIds.map((String id) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(dialogContext).pop(id),
                  icon: Icon(id == 'password' ? Icons.password_rounded : Icons.verified_user_outlined),
                  label: Text('Continue with ${_providerDisplayName(id)}'),
                ),
              ),
            )),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (!mounted || providerId == null) return;

    String? password;
    if (providerId == 'password') {
      final TextEditingController passwordController = TextEditingController();
      password = await showDialog<String>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('Confirm account deletion'),
          content: TextField(
            controller: passwordController,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Current password'),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.destructiveRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(passwordController.text),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      passwordController.dispose();
      if (!mounted || password == null) return;
      if (password.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter your password to continue.')),
        );
        return;
      }
    }

    setState(() => _isDeletingAccount = true);
    try {
      await AuthRepository().deleteAccount(
        providerId: providerId,
        password: password,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Account deletion could not finish: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }
  }

  String _providerDisplayName(String providerId) {
    if (providerId == 'password') return 'Email and password';
    final String name = providerId.split('.').first;
    if (name.isEmpty) return 'your account';
    return '${name[0].toUpperCase()}${name.substring(1)}';
  }

  Future<void> _openProfileModal() async {
    final ProfileModalAction? action = await showProfileDetailModal(
      context,
      displayName: _resolvedName,
      email: _resolvedEmail,
      notesCount: widget.notesCount,
      decksCount: widget.decksCount,
      learnedCount: widget.learnedCount,
    );

    if (!mounted || action == null) return;
    switch (action) {
      case ProfileModalAction.editProfile:
        await _openEditProfile();
      case ProfileModalAction.signOut:
        await _signOut();
    }
  }

  Future<void> _openEditProfile() async {
    final String? updatedName = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => EditProfileScreen(
          initialUsername: _resolvedName,
          onSaveUsername: AuthRepository().updateDisplayName,
        ),
      ),
    );
    if (!mounted || updatedName == null || updatedName.trim().isEmpty) return;
    setState(() => _editedDisplayName = updatedName.trim());
  }

  @override
  Widget build(BuildContext context) {
    final String resolvedName = _resolvedName;
    final String resolvedEmail = _resolvedEmail;

    final Widget scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 116),
          children: <Widget>[
              const Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  OwliMascotBadge(
                    size: 92,
                    showOrbits: true,
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Account',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Your Owli profile',
                          style: TextStyle(
                            color: AppColors.moonLavender,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 12),
                        FloatingTagPill(
                          label: 'Hello there',
                          dotColor: AppColors.goldAccent,
                          tiltDegrees: -2.5,
                        ),
                        SizedBox(height: 6),
                        Padding(
                          padding: EdgeInsets.only(left: 56),
                          child: FloatingTagPill(
                            label: 'All set',
                            dotColor: AppColors.cosmicAqua,
                            tiltDegrees: 2.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              CosmicEntrance(
                index: 1,
                child: CosmicCard(
                  key: const ValueKey('account_profile_card'),
                  showBackPlate: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  onTap: _openProfileModal,
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 60,
                        height: 60,
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.softLavender,
                          shape: BoxShape.circle,
                        ),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.primaryPurple,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.person_outline_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              resolvedName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.deepPlum,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              resolvedEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.mutedPlum,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.deepPlum,
                        size: 28,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              const Text(
                'App Info',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),

              const CosmicEntrance(
                index: 2,
                child: _AppInfoCard(
                  icon: Icons.auto_awesome_outlined,
                  iconBackground: AppColors.softLavender,
                  iconColor: AppColors.primaryPurple,
                  label: 'App Version',
                  value: 'v1.0.0 (MVP)',
                ),
              ),
              const SizedBox(height: 12),

              const CosmicEntrance(
                index: 3,
                child: _AppInfoCard(
                  icon: Icons.check_rounded,
                  iconBackground: AppColors.warmCream,
                  iconColor: AppColors.warmCreamForeground,
                  label: 'Sync Status',
                  value: 'Connected to Firebase',
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                key: const ValueKey('account_accessibility_button'),
                onPressed: _openAccessibilitySettings,
                icon: const Icon(Icons.accessibility_new_rounded),
                label: const Text('Accessibility Settings'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                  minimumSize: const Size(double.infinity, 50),
                  shape: const StadiumBorder(),
                ),
              ),
              const SizedBox(height: 24),

              if (_currentUser != null) ...<Widget>[
                CosmicEntrance(
                  index: 4,
                  child: OutlinedButton.icon(
                    key: const ValueKey('account_export_data_button'),
                    onPressed: _isExportingData ? null : _exportData,
                    icon: const Icon(Icons.download_outlined),
                    label: Text(
                      _isExportingData ? 'Preparing export…' : 'Export My Data',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryPurple,
                      side: const BorderSide(color: AppColors.lavenderBorder),
                      minimumSize: const Size(double.infinity, 52),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              CosmicEntrance(
                index: 5,
                child: ElevatedButton(
                  key: const ValueKey('account_sign_out_button'),
                  onPressed: _signOut,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cardSurface,
                    foregroundColor: AppColors.destructiveRed,
                    minimumSize: const Size(double.infinity, 54),
                    shape: const StadiumBorder(),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Sign Out',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (_currentUser != null) ...<Widget>[
                const SizedBox(height: 14),
                CosmicEntrance(
                  index: 5,
                  child: OutlinedButton(
                    key: const ValueKey('account_delete_button'),
                    onPressed: _isDeletingAccount ? null : _deleteAccount,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.destructiveRed,
                      side: const BorderSide(
                        color: AppColors.destructiveRed,
                      ),
                      minimumSize: const Size(double.infinity, 52),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      _isDeletingAccount ? 'Deleting account…' : 'Delete Account',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

    if (!widget.showBackground) {
      return scaffold;
    }

    return CosmicBackground(child: scaffold);
  }
}

class _AppInfoCard extends StatelessWidget {
  const _AppInfoCard({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return CosmicCard(
      showBackPlate: false,
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: iconBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.mutedPlum,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.deepPlum,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
