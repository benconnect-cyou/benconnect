import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/application/auth_controller.dart';

/// Responsive Hülle: Seitenleiste ab 840 px Breite, untere Leiste auf schmalen Geräten.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  static const _destinations = [
    _Destination('/groups', 'Lerngruppen', Icons.groups_outlined, Icons.groups),
    _Destination(
      '/rooms',
      'Lernräume',
      Icons.meeting_room_outlined,
      Icons.meeting_room,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).matchedLocation;
    final selected = _destinations.indexWhere(
      (d) => location.startsWith(d.path),
    );
    final wide = MediaQuery.sizeOf(context).width >= 840;

    void onSelect(int index) => context.go(_destinations[index].path);

    final user = ref.watch(authControllerProvider).user;

    final content = Scaffold(
      appBar: AppBar(
        title: Text(_destinations[selected < 0 ? 0 : selected].label),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Konto',
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (value) {
              if (value == 'logout') {
                ref.read(authControllerProvider.notifier).signOut();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(enabled: false, child: Text(user?.name ?? '')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'logout', child: Text('Abmelden')),
            ],
          ),
        ],
      ),
      body: SafeArea(child: child),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: selected < 0 ? 0 : selected,
              onDestinationSelected: onSelect,
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              ],
            ),
    );

    if (!wide) return content;

    return Row(
      children: [
        NavigationRail(
          selectedIndex: selected < 0 ? 0 : selected,
          onDestinationSelected: onSelect,
          labelType: NavigationRailLabelType.all,
          destinations: [
            for (final d in _destinations)
              NavigationRailDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: Text(d.label),
              ),
          ],
        ),
        const VerticalDivider(width: 1),
        Expanded(child: content),
      ],
    );
  }
}

class _Destination {
  const _Destination(this.path, this.label, this.icon, this.selectedIcon);

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
