import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Displays a floating Cosmic Purple feedback banner with a circular status
/// icon badge on the left and crisp deep plum message text.
///
/// Clears any active or queued snackbars before displaying the new banner.
void showCosmicSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final Color iconColor =
      isError ? AppColors.destructiveRed : AppColors.positiveMint;
  final Color badgeFill = isError
      ? AppColors.destructiveRed.withValues(alpha: 0.12)
      : AppColors.positiveMint.withValues(alpha: 0.14);
  final Color borderColor = isError
      ? AppColors.destructiveRed.withValues(alpha: 0.32)
      : AppColors.lavenderBorder;
  final IconData iconData =
      isError ? Icons.error_outline_rounded : Icons.check_rounded;

  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.cardSurface,
        elevation: 8,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor, width: 1.4),
        ),
        content: Row(
          children: <Widget>[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: badgeFill,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(iconData, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.deepPlum,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}
