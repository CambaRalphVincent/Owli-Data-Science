import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../../auth/data/auth_repository.dart';
import '../widgets/profile_detail_modal.dart';
import 'edit_profile_screen.dart';

/// Cosmic Purple Account tab matching `Account_3.png`, wired to
/// [ProfileDetailModal], [EditProfileScreen], and existing sign-out logic.
class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    this.displayName,
    this.email,
    this.onSignOut,
    this.notesCount = 12,
    this.decksCount = 4,
    this.learnedCount = 28,
    this.showBackground = true,
  });

  final String? displayName;
  final String? email;
  final VoidCallback? onSignOut;
  final int notesCount;
  final int decksCount;
  final int learnedCount;
  final bool showBackground;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  String? _editedDisplayName;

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
    if (widget.onSignOut != null) {
      widget.onSignOut!();
      return;
    }
    if (Firebase.apps.isNotEmpty) {
      await AuthRepository().signOut();
    }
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
        builder: (_) => EditProfileScreen(initialUsername: _resolvedName),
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
              // Header: Mascot badge + Account title + subtitle + tilted pills.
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

              // Tappable Profile Card -> opens ProfileDetailModal.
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
              const SizedBox(height: 24),

              // Full-width white pill Sign Out button with destructive red text.
              CosmicEntrance(
                index: 4,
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
