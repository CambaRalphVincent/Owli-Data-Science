import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/cosmic_widgets.dart';
import '../data/auth_repository.dart';

/// Blocks cloud app access until the signed-in account verifies its email.
class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen>
    with WidgetsBindingObserver {
  AuthRepository? _cachedAuthRepository;

  bool _isChecking = false;
  bool _isSending = false;
  String? _statusMessage;

  AuthRepository? get _authRepository => Firebase.apps.isNotEmpty
      ? (_cachedAuthRepository ??= AuthRepository())
      : null;

  String get _email =>
      _authRepository?.currentUser?.email ?? 'your email address';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isChecking) {
      _checkVerification(silent: true);
    }
  }

  Future<void> _checkVerification({bool silent = false}) async {
    final AuthRepository? repository = _authRepository;
    if (_isChecking || repository == null) return;
    setState(() {
      _isChecking = true;
      if (!silent) _statusMessage = null;
    });

    try {
      final bool verified = await repository.refreshEmailVerification();
      if (!mounted) return;
      if (verified) {
        context.go('/home');
      } else if (!silent) {
        setState(() {
          _statusMessage =
              'We have not received confirmation yet. Open the link in your email, then check again.';
        });
      }
    } on FirebaseAuthException catch (error) {
      if (!mounted || silent) return;
      setState(() {
        _statusMessage = error.message ??
            'Could not check verification status. Check your connection and try again.';
      });
    } catch (_) {
      if (!mounted || silent) return;
      setState(() {
        _statusMessage =
            'Could not check verification status. Check your connection and try again.';
      });
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Future<void> _resendVerification() async {
    final AuthRepository? repository = _authRepository;
    if (_isSending || repository == null) return;
    setState(() {
      _isSending = true;
      _statusMessage = null;
    });

    try {
      await repository.resendVerificationEmail();
      if (!mounted) return;
      setState(() {
        _statusMessage = 'A new verification link was sent to $_email.';
      });
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _statusMessage = error.message ??
            'Could not send the verification email. Please try again later.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Could not send the verification email. Check your connection and try again.';
      });
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _signOut() async {
    final AuthRepository? repository = _authRepository;
    if (repository != null) {
      await repository.signOut();
    }
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 56, 24, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: CosmicEntrance(
                  index: 0,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: <Widget>[
                      CosmicCard(
                        showBackPlate: true,
                        padding: const EdgeInsets.fromLTRB(24, 54, 24, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const Center(
                              child: FloatingTagPill(
                                label: 'Almost there',
                                dotColor: AppColors.warmGold,
                                tiltDegrees: -1.5,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Center(
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: const BoxDecoration(
                                  color: AppColors.softLavender,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.mark_email_unread_outlined,
                                  color: AppColors.cosmicViolet,
                                  size: 28,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Verify your email',
                              textAlign: TextAlign.center,
                              style: AppTypography.screenTitle(
                                color: AppColors.deepPlum,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'We sent a verification link to $_email. Open it in your email app, such as Gmail, then return here to continue.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodyMuted().copyWith(
                                fontSize: 14.5,
                              ),
                            ),
                            if (_statusMessage != null) ...<Widget>[
                              const SizedBox(height: 16),
                              Semantics(
                                liveRegion: true,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.softLavender,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.lavenderBorder,
                                    ),
                                  ),
                                  child: Text(
                                    _statusMessage!,
                                    textAlign: TextAlign.center,
                                    style: AppTypography.label(
                                      color: AppColors.cosmicViolet,
                                    ).copyWith(fontSize: 13, height: 1.4),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: _isChecking
                                  ? null
                                  : () => _checkVerification(),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.cosmicViolet,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(double.infinity, 52),
                                shape: const StadiumBorder(),
                              ),
                              child: _isChecking
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      "I've verified my email",
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: _isSending
                                  ? null
                                  : _resendVerification,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.cosmicViolet,
                                backgroundColor: AppColors.softLavender,
                                side: const BorderSide(
                                  color: AppColors.lavenderBorder,
                                ),
                                minimumSize: const Size(double.infinity, 48),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                _isSending
                                    ? 'Sending link...'
                                    : 'Resend verification link',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: _signOut,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.mutedPlum,
                                minimumSize: const Size(double.infinity, 44),
                                shape: const StadiumBorder(),
                              ),
                              child: const Text(
                                'Sign out',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Positioned(
                        top: -40,
                        child: OwliMascotBadge.modal(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
