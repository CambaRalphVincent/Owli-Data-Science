import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_motion.dart';
import '../../../../core/widgets/owli_mascot_badge.dart';

/// Action chosen from [ProfileDetailModal].
enum ProfileModalAction {
  editProfile,
  signOut,
}

/// Presents [ProfileDetailModal] over a dimmed cosmic scrim.
Future<ProfileModalAction?> showProfileDetailModal(
  BuildContext context, {
  required String displayName,
  required String email,
  int notesCount = 12,
  int decksCount = 4,
  int learnedCount = 28,
}) {
  return showDialog<ProfileModalAction>(
    context: context,
    barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
    builder: (_) => ProfileDetailModal(
      displayName: displayName,
      email: email,
      notesCount: notesCount,
      decksCount: decksCount,
      learnedCount: learnedCount,
    ),
  );
}

/// White rounded (`28.0`) profile detail modal with overlapping
/// [OwliMascotBadge.modal], close `X` button, user identity, 3 stat tiles,
/// read-only `Account Details`, `#7C2AE8` `Edit Profile` button, and
/// `#F4EFFD` `Sign Out` button.
class ProfileDetailModal extends StatelessWidget {
  const ProfileDetailModal({
    super.key,
    required this.displayName,
    required this.email,
    this.notesCount = 12,
    this.decksCount = 4,
    this.learnedCount = 28,
  });

  final String displayName;
  final String email;
  final int notesCount;
  final int decksCount;
  final int learnedCount;

  static const double _badgeSize = 78;
  static const double _badgeOverlap = _badgeSize / 2;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        child: Stack(
          alignment: Alignment.topCenter,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: _badgeOverlap),
              child: CosmicModalEntrance(
                child: Container(
                  width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.cosmicGradientBottom.withValues(
                        alpha: 0.34,
                      ),
                      blurRadius: 32,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(
                        height: 38,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            key: const ValueKey('profile_modal_close_button'),
                            tooltip: 'Close',
                            onPressed: () => Navigator.of(context).pop(),
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.softLavender,
                              foregroundColor: AppColors.deepPlum,
                              fixedSize: const Size(38, 38),
                              padding: EdgeInsets.zero,
                            ),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        displayName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.deepPlum,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.mutedPlum,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _ProfileStatTile(
                              value: '$notesCount',
                              label: 'Notes',
                              backgroundColor: AppColors.softLavender,
                              foregroundColor: const Color(0xFF4C1D95),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ProfileStatTile(
                              value: '$decksCount',
                              label: 'Decks',
                              backgroundColor: AppColors.primaryPurple,
                              foregroundColor: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ProfileStatTile(
                              value: '$learnedCount',
                              label: 'Learned',
                              backgroundColor: AppColors.warmCream,
                              foregroundColor: AppColors.warmCreamForeground,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Account Details',
                        style: TextStyle(
                          color: AppColors.deepPlum,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _ReadOnlyDetailTile(
                        icon: Icons.person_outline_rounded,
                        label: 'Username',
                        value: displayName,
                      ),
                      const SizedBox(height: 10),
                      _ReadOnlyDetailTile(
                        icon: Icons.mail_outline_rounded,
                        label: 'Email',
                        value: email,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        key: const ValueKey('profile_modal_edit_button'),
                        onPressed: () => Navigator.of(context)
                            .pop(ProfileModalAction.editProfile),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryPurple,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 52),
                          shape: const StadiumBorder(),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Edit Profile',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        key: const ValueKey('profile_modal_sign_out_button'),
                        onPressed: () => Navigator.of(context)
                            .pop(ProfileModalAction.signOut),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.softLavender,
                          foregroundColor: AppColors.destructiveRed,
                          minimumSize: const Size(double.infinity, 52),
                          shape: const StadiumBorder(),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Sign Out',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ),
            ),
            const OwliMascotBadge.modal(),
          ],
        ),
      ),
    );
  }
}

class _ProfileStatTile extends StatelessWidget {
  const _ProfileStatTile({
    required this.value,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String value;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              color: foregroundColor,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyDetailTile extends StatelessWidget {
  const _ReadOnlyDetailTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.softLavender,
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        border: Border.all(color: AppColors.lavenderBorder),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppColors.cardSurface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: AppColors.primaryPurple,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.mutedPlum,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.deepPlum,
                    fontSize: 14,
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
