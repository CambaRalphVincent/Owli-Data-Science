import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:owli/features/auth/data/auth_providers.dart';

import 'sign_in_screen.dart';

/// `/login` route entrypoint backed by the Cosmic Purple [SignInScreen]
/// and wired to [authRepositoryProvider].
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SignInScreen(
      initialCreateAccount: false,
      onSignIn: (String email, String password) =>
          ref.read(authRepositoryProvider).signIn(email, password),
      onSignUp: (String name, String email, String password) =>
          ref.read(authRepositoryProvider).signUp(name, email, password),
    );
  }
}
