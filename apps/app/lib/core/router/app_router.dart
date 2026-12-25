import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/groups/presentation/group_chat_page.dart';
import '../../features/groups/presentation/groups_page.dart';
import '../../features/rooms/presentation/rooms_page.dart';
import '../../features/shell/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(authControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  // Die gespeicherte Sitzung wird beim Start einmal geprüft.
  Future.microtask(() => ref.read(authControllerProvider.notifier).restore());

  final router = GoRouter(
    initialLocation: '/groups',
    refreshListenable: refresh,
    redirect: (context, state) {
      final status = ref.read(authControllerProvider).status;
      final location = state.matchedLocation;
      if (status == AuthStatus.unknown) {
        return location == '/splash' ? null : '/splash';
      }
      if (status == AuthStatus.signedOut) {
        return location == '/login' ? null : '/login';
      }
      // Angemeldet: Login und Splash führen zur Startseite.
      if (location == '/login' || location == '/splash') return '/groups';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/groups',
            builder: (context, state) => const GroupsPage(),
            routes: [
              GoRoute(
                path: ':id/chat',
                builder: (context, state) =>
                    GroupChatPage(groupId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: '/rooms',
            builder: (context, state) => const RoomsPage(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
