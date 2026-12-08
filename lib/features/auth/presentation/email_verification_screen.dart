import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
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
  final AuthRepository _authRepository = AuthRepository();

  bool _isChecking = false;
  bool _isSending = false;
  String? _statusMessage;

  String get _email => _authRepository.currentUser?.email ?? 'your email address';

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
    if (_isChecking) return;
    setState(() {
      _isChecking = true;
      if (!silent) _statusMessage = null;
    });

    try {
      final bool verified =
          await _authRepository.refreshEmailVerification();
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
    if (_isSending) return;
    setState(() {
      _isSending = true;
      _statusMessage = null;
    });

    try {
      await _authRepository.resendVerificationEmail();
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
    await _authRepository.signOut();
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
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: CosmicCard(
                  showBackPlate: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Icon(
                        Icons.mark_email_unread_outlined,
                        color: AppColors.primaryPurple,
                        size: 48,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Verify your email',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.deepPlum,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'We sent a verification link to $_email. Open it in your email app, such as Gmail, then return here to continue.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.mutedPlum,
                          fontSize: 15,
                          height: 1.45,
                        ),
                      ),
                      if (_statusMessage != null) ...<Widget>[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _statusMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.primaryPurple,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _isChecking
                            ? null
                            : () => _checkVerification(),
                        child: _isChecking
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text("I've verified my email"),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _isSending ? null : _resendVerification,
                        child: Text(
                          _isSending
                              ? 'Sending link...'
                              : 'Resend verification link',
                        ),
                      ),
                      TextButton(
                        onPressed: _signOut,
                        child: const Text('Sign out'),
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
