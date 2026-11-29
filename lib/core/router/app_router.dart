import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:owli/features/auth/data/auth_providers.dart';
import 'package:owli/features/auth/presentation/login_screen.dart';
import 'package:owli/features/auth/presentation/signup_screen.dart';

import '../navigation/authenticated_app_shell.dart';

class _AuthRefresh extends ChangeNotifier {
  late final StreamSubscription<User?> _sub;

  _AuthRefresh(Stream<User?> stream) {
    _sub = stream.listen((_) {
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final authRepository = ref.read(
    authRepositoryProvider,
  );

  final refresh = _AuthRefresh(
    authRepository.authChanges(),
  );

  final router = GoRouter(
    initialLocation: '/home',

    refreshListenable: refresh,

    redirect: (context, state) {
      final user = authRepository.currentUser;
      final location = state.matchedLocation;

      final onAuthPage =
          location == '/login' ||
          location == '/signup';

      if (user == null) {
        return onAuthPage ? null : '/login';
      }

      if (onAuthPage) {
        return '/home';
      }

      return null;
    },

    routes: [
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginScreen(),
      ),

      GoRoute(
        path: '/signup',
        builder: (_, _) => const SignupScreen(),
      ),

      GoRoute(
        path: '/home',

        pageBuilder: (context, state) {
          final user = authRepository.currentUser;

          if (user == null) {
            return MaterialPage<void>(
              key: state.pageKey,
              child: const LoginScreen(),
            );
          }

          return MaterialPage<void>(
            key: ValueKey('home-${user.uid}'),

            child: AuthenticatedAppShell(
              key: ValueKey(user.uid),
            ),
          );
        },
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});