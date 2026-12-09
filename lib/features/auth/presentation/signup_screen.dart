import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:owli/features/auth/data/auth_providers.dart';

import 'sign_in_screen.dart';

/// `/signup` route entrypoint backed by the Cosmic Purple [SignInScreen]
/// initialized to Create account mode and wired to [authRepositoryProvider].
class SignupScreen extends ConsumerWidget {
  const SignupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SignInScreen(
      initialCreateAccount: true,
      onSignIn: (String email, String password) =>
          ref.read(authRepositoryProvider).signIn(email, password),
      onSignUp: (String name, String email, String password) =>
          ref.read(authRepositoryProvider).signUp(name, email, password),
    );
  }
}
