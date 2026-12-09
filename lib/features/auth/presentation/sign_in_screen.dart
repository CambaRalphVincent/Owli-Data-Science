import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/cosmic_widgets.dart';
import '../data/auth_repository.dart';

/// Unified Cosmic Purple authentication screen supporting both **Sign in**
/// and **Create account** modes via an in-card pill segmented switcher.
class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    this.initialCreateAccount = false,
    this.onSignIn,
    this.onSignUp,
    this.onResetPassword,
  });

  final bool initialCreateAccount;
  final Future<void> Function(String email, String password)? onSignIn;
  final Future<void> Function(String name, String email, String password)?
      onSignUp;
  final Future<void> Function(String email)? onResetPassword;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  late bool _creatingAccount = widget.initialCreateAccount;
  bool _submitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _rememberMe = true;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  int _computePasswordStrength(String password) {
    if (password.isEmpty) return 0;
    int score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 8) score++;
    if (RegExp(r'\d').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) ||
        RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-]').hasMatch(password) ||
        password.length >= 12) {
      score++;
    }
    return score.clamp(0, 4);
  }

  Color _strengthSegmentColor(int score) {
    return switch (score) {
      1 => AppColors.destructiveRed,
      2 => AppColors.goldAccent,
      3 => AppColors.primaryPurple,
      4 => AppColors.positiveMint,
      _ => AppColors.lavenderBorder,
    };
  }

  void _switchMode(bool createAccount) {
    if (_submitting || _creatingAccount == createAccount) return;
    setState(() {
      _creatingAccount = createAccount;
      _errorMessage = null;
      _formKey.currentState?.reset();
    });
  }

  Future<void> _handleForgotPassword() async {
    final String email = _emailController.text.trim();
    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showCosmicSnackBar(
        context,
        'Enter your email above to receive a reset link.',
        isError: true,
      );
      return;
    }

    try {
      if (widget.onResetPassword != null) {
        await widget.onResetPassword!(email);
      } else if (Firebase.apps.isNotEmpty) {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      }
      if (!mounted) return;
      showCosmicSnackBar(
        context,
        'Password reset link sent to $email.',
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      showCosmicSnackBar(
        context,
        _authError(error),
        isError: true,
      );
    } catch (_) {
      if (!mounted) return;
      showCosmicSnackBar(
        context,
        'Unable to send password reset email right now.',
        isError: true,
      );
    }
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      if (_creatingAccount) {
        final Future<void> Function(String, String, String) signUp =
            widget.onSignUp ?? AuthRepository().signUp;
        await signUp(
          _usernameController.text,
          _emailController.text,
          _passwordController.text,
        );
      } else {
        final Future<void> Function(String, String) signIn =
            widget.onSignIn ?? AuthRepository().signIn;
        await signIn(
          _emailController.text,
          _passwordController.text,
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _errorMessage = _authError(error));
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message ?? 'Firebase error (${error.code}).';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = authErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _authError(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid email address.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Email or password is incorrect.',
      'email-already-in-use' =>
        'An account already uses this email. Try signing in.',
      'weak-password' => 'Choose a stronger password (at least 6 characters).',
      'operation-not-allowed' =>
        'Email/password sign-in is disabled in Firebase Authentication.',
      'network-request-failed' => 'Network error. Check your connection.',
      _ => error.message ?? 'Authentication failed (${error.code}).',
    };
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppColors.softLavender,
      hintStyle: const TextStyle(
        color: AppColors.mutedPlum,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Icon(
        prefixIcon,
        color: AppColors.primaryPurple,
        size: 20,
      ),
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: const BorderSide(color: AppColors.lavenderBorder, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: const BorderSide(color: AppColors.lavenderBorder, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: const BorderSide(color: AppColors.primaryPurple, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide:
            const BorderSide(color: AppColors.destructiveRed, width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide:
            const BorderSide(color: AppColors.destructiveRed, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int passwordStrength =
        _computePasswordStrength(_passwordController.text);

    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildHeroHeader(),
                    const SizedBox(height: 20),
                    CosmicCard(
                      showBackPlate: false,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _AuthModeSwitcher(
                              creatingAccount: _creatingAccount,
                              onSelectSignIn: () => _switchMode(false),
                              onSelectCreateAccount: () => _switchMode(true),
                            ),
                            const SizedBox(height: 20),
                            if (_creatingAccount) ...<Widget>[
                              const _FieldLabel('Username'),
                              const SizedBox(height: 6),
                              TextFormField(
                                key: const ValueKey('auth_username_field'),
                                controller: _usernameController,
                                style: const TextStyle(
                                  color: AppColors.deepPlum,
                                ),
                                textInputAction: TextInputAction.next,
                                autofillHints: const <String>[
                                  AutofillHints.username,
                                ],
                                decoration: _fieldDecoration(
                                  hint: 'Choose a username',
                                  prefixIcon: Icons.person_outline_rounded,
                                ),
                                validator: (String? value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Enter a username';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                            ],
                            const _FieldLabel('Email'),
                            const SizedBox(height: 6),
                            TextFormField(
                              key: const ValueKey('auth_email_field'),
                              controller: _emailController,
                              style: const TextStyle(
                                color: AppColors.deepPlum,
                              ),
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const <String>[
                                AutofillHints.email,
                              ],
                              textInputAction: TextInputAction.next,
                              decoration: _fieldDecoration(
                                hint: 'you@example.com',
                                prefixIcon: Icons.mail_outline_rounded,
                              ),
                              validator: (String? value) {
                                final String trimmed = value?.trim() ?? '';
                                if (trimmed.isEmpty) {
                                  return 'Enter your email';
                                }
                                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                    .hasMatch(trimmed)) {
                                  return 'Enter a valid email';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            const _FieldLabel('Password'),
                            const SizedBox(height: 6),
                            TextFormField(
                              key: const ValueKey('auth_password_field'),
                              controller: _passwordController,
                              style: const TextStyle(
                                color: AppColors.deepPlum,
                              ),
                              obscureText: _obscurePassword,
                              autofillHints: <String>[
                                _creatingAccount
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              textInputAction: _creatingAccount
                                  ? TextInputAction.next
                                  : TextInputAction.done,
                              onChanged: (_) {
                                if (_creatingAccount) {
                                  setState(() {});
                                }
                              },
                              onFieldSubmitted: (_) {
                                if (!_creatingAccount) {
                                  _submit();
                                }
                              },
                              decoration: _fieldDecoration(
                                hint: _creatingAccount
                                    ? 'Create a password'
                                    : 'Enter your password',
                                prefixIcon: Icons.lock_outline_rounded,
                                suffix: _PasswordToggleButton(
                                  key: const ValueKey('auth_password_toggle'),
                                  obscured: _obscurePassword,
                                  onPressed: () {
                                    setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    );
                                  },
                                ),
                              ),
                              validator: (String? value) {
                                if (value == null || value.isEmpty) {
                                  return 'Enter your password';
                                }
                                if (_creatingAccount && value.length < 6) {
                                  return 'Use at least 6 characters';
                                }
                                return null;
                              },
                            ),
                            if (_creatingAccount) ...<Widget>[
                              const SizedBox(height: 10),
                              _PasswordStrengthBar(
                                strength: passwordStrength,
                                activeColor:
                                    _strengthSegmentColor(passwordStrength),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Use 8+ characters with a number',
                                style: TextStyle(
                                  color: AppColors.mutedPlum,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 14),
                              const _FieldLabel('Confirm Password'),
                              const SizedBox(height: 6),
                              TextFormField(
                                key: const ValueKey(
                                  'auth_confirm_password_field',
                                ),
                                controller: _confirmPasswordController,
                                style: const TextStyle(
                                  color: AppColors.deepPlum,
                                ),
                                obscureText: _obscureConfirmPassword,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: _fieldDecoration(
                                  hint: 'Re-enter your password',
                                  prefixIcon: Icons.verified_user_outlined,
                                  suffix: _PasswordToggleButton(
                                    key: const ValueKey(
                                      'auth_confirm_password_toggle',
                                    ),
                                    obscured: _obscureConfirmPassword,
                                    onPressed: () {
                                      setState(
                                        () => _obscureConfirmPassword =
                                            !_obscureConfirmPassword,
                                      );
                                    },
                                  ),
                                ),
                                validator: (String? value) {
                                  if (value != _passwordController.text) {
                                    return 'Passwords do not match';
                                  }
                                  return null;
                                },
                              ),
                            ] else ...<Widget>[
                              const SizedBox(height: 10),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: <Widget>[
                                  InkWell(
                                    onTap: () {
                                      setState(
                                        () => _rememberMe = !_rememberMe,
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: Checkbox(
                                            key: const ValueKey(
                                              'auth_remember_me_checkbox',
                                            ),
                                            value: _rememberMe,
                                            activeColor:
                                                AppColors.primaryPurple,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            side: const BorderSide(
                                              color: AppColors.lavenderBorder,
                                              width: 1.5,
                                            ),
                                            onChanged: (bool? value) {
                                              setState(
                                                () => _rememberMe =
                                                    value ?? false,
                                              );
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Remember me',
                                          style: TextStyle(
                                            color: AppColors.deepPlum,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey(
                                      'auth_forgot_password_button',
                                    ),
                                    onPressed: _submitting
                                        ? null
                                        : _handleForgotPassword,
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.primaryPurple,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      'Forgot password?',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (_errorMessage != null) ...<Widget>[
                              const SizedBox(height: 12),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.destructiveRed,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            _CosmicGradientPillButton(
                              key: const ValueKey('auth_submit_button'),
                              label: _creatingAccount
                                  ? 'Create account'
                                  : 'Sign in',
                              isLoading: _submitting,
                              onPressed: _submitting ? null : _submit,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: <Widget>[
                        _FeatureTranslucentPill(
                          label: 'Notes',
                          dotColor: AppColors.lavenderBackPlate,
                        ),
                        _FeatureTranslucentPill(
                          label: 'Flashcards',
                          dotColor: AppColors.orchidPink,
                        ),
                        _FeatureTranslucentPill(
                          label: 'Progress',
                          dotColor: AppColors.cosmicAqua,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroHeader() {
    final String leftPillLabel = _creatingAccount ? 'New deck' : '12 cards';
    final String rightPillLabel =
        _creatingAccount ? 'Day 1 streak' : '70% mastered';
    final String subtitle = _creatingAccount
        ? 'Start your little library today.'
        : 'Catch a thought. Make it something wonderful.';

    return Column(
      children: <Widget>[
        SizedBox(
          height: 146,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              const OwliMascotBadge(
                size: 92,
                showOrbits: true,
              ),
              Positioned(
                left: 0,
                top: 22,
                child: FloatingTagPill(
                  label: leftPillLabel,
                  dotColor: AppColors.goldAccent,
                  tiltDegrees: -3.0,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 14,
                child: FloatingTagPill(
                  label: rightPillLabel,
                  dotColor: AppColors.cosmicAqua,
                  tiltDegrees: 3.0,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Owli',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.moonLavender,
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.90),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.deepPlum,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _AuthModeSwitcher extends StatelessWidget {
  const _AuthModeSwitcher({
    required this.creatingAccount,
    required this.onSelectSignIn,
    required this.onSelectCreateAccount,
  });

  final bool creatingAccount;
  final VoidCallback onSelectSignIn;
  final VoidCallback onSelectCreateAccount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.softLavender,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: AppColors.lavenderBorder),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SwitcherPill(
              key: const ValueKey('auth_tab_sign_in'),
              label: 'Sign in',
              selected: !creatingAccount,
              onTap: onSelectSignIn,
            ),
          ),
          Expanded(
            child: _SwitcherPill(
              key: const ValueKey('auth_tab_create_account'),
              label: 'Create account',
              selected: creatingAccount,
              onTap: onSelectCreateAccount,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitcherPill extends StatelessWidget {
  const _SwitcherPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: AppColors.primaryPurple.withValues(alpha: 0.30),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.mutedPlum,
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordToggleButton extends StatelessWidget {
  const _PasswordToggleButton({
    super.key,
    required this.obscured,
    required this.onPressed,
  });

  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryPurple,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        minimumSize: const Size(0, 40),
      ),
      child: Text(
        obscured ? 'Show' : 'Hide',
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({
    required this.strength,
    required this.activeColor,
  });

  final int strength;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List<Widget>.generate(4, (int index) {
        final bool filled = index < strength;
        return Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(right: index < 3 ? 6 : 0),
            decoration: BoxDecoration(
              color: filled ? activeColor : AppColors.lavenderBorder,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            ),
          ),
        );
      }),
    );
  }
}

class _CosmicGradientPillButton extends StatelessWidget {
  const _CosmicGradientPillButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusInput);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            AppColors.primaryPurple,
            Color(0xFFA855F7),
          ],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primaryPurple.withValues(alpha: 0.36),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
        child: isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

class _FeatureTranslucentPill extends StatelessWidget {
  const _FeatureTranslucentPill({
    required this.label,
    required this.dotColor,
  });

  final String label;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
