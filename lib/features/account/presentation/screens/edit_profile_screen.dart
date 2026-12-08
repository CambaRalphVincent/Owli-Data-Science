import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';

/// Cosmic Purple Edit Profile screen.
///
/// Updates the authenticated Firebase user's `displayName` when Firebase is
/// initialized and returns the trimmed username to the caller.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.initialUsername,
    this.onSaveUsername,
  });

  final String initialUsername;

  /// Optional override invoked when saving (useful for tests or custom
  /// persistence). When omitted, updates `FirebaseAuth.instance.currentUser`
  /// if Firebase is initialized.
  final Future<void> Function(String newUsername)? onSaveUsername;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController = TextEditingController(
    text: widget.initialUsername,
  );

  bool _saving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _usernameController.text.trim() != widget.initialUsername.trim();

  Future<void> _requestClose() async {
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop();
      return;
    }
    final CosmicUnsavedChangesChoice? choice =
        await showCosmicUnsavedChangesDialog(context);
    if (!mounted || choice == null || choice == CosmicUnsavedChangesChoice.cancel) {
      return;
    }
    if (choice == CosmicUnsavedChangesChoice.discard) {
      Navigator.of(context).pop();
    } else {
      await _saveChanges(confirmEdit: false);
    }
  }

  Future<void> _saveChanges({bool confirmEdit = true}) async {
    if (_saving || !_formKey.currentState!.validate()) return;

    final String trimmed = _usernameController.text.trim();
    if (confirmEdit && _hasUnsavedChanges) {
      final bool? confirmed = await showCosmicConfirmDialog(
        context,
        title: 'Save changes?',
        message: 'Update your profile name?',
        confirmLabel: 'Save Changes',
        isDestructive: false,
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      if (widget.onSaveUsername != null) {
        await widget.onSaveUsername!(trimmed);
      } else if (Firebase.apps.isNotEmpty) {
        final User? user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          await user.updateDisplayName(trimmed);
          await user.reload();
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop<String>(trimmed);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorMessage = 'Could not update your profile right now. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<String>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, String? result) {
        if (!didPop) unawaited(_requestClose());
      },
      child: CosmicBackground(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Material(
                    color: AppColors.cardSurface,
                    shape: const CircleBorder(),
                    elevation: 0,
                    child: InkWell(
                      key: const ValueKey('edit_profile_back_button'),
                      onTap: _saving ? null : _requestClose,
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: AppColors.deepPlum,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    OwliMascotBadge(
                      size: 88,
                      showOrbits: true,
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Edit Profile',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: 16),
                          FloatingTagPill(
                            label: 'Make it yours',
                            dotColor: AppColors.goldAccent,
                            tiltDegrees: -2.0,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                CosmicCard(
                  showBackPlate: false,
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Text(
                          'Profile Details',
                          style: TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Username',
                          style: TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const ValueKey('edit_profile_username_field'),
                          controller: _usernameController,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _saveChanges(),
                          style: const TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Enter your username',
                          ),
                          validator: (String? value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter a username';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'This is how your name appears in Owli.',
                          style: TextStyle(
                            color: AppColors.mutedPlum,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_errorMessage != null) ...<Widget>[
                          const SizedBox(height: 12),
                          Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppColors.destructiveRed,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton(
                  key: const ValueKey('edit_profile_save_button'),
                  onPressed: _saving ? null : () => _saveChanges(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cardSurface,
                    foregroundColor: AppColors.deepPlum,
                    minimumSize: const Size(double.infinity, 54),
                    shape: const StadiumBorder(),
                    elevation: 0,
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppColors.primaryPurple,
                          ),
                        )
                      : const Text(
                          'Save Changes',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const ValueKey('edit_profile_cancel_button'),
                  onPressed: _saving ? null : _requestClose,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 54),
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.34),
                      width: 1.2,
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
