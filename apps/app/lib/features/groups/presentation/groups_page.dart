import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../data/groups_repository.dart';
import '../domain/study_group.dart';

/// Suchbegriff für die Lerngruppen-Liste.
final groupQueryProvider = NotifierProvider<GroupQuery, String>(GroupQuery.new);

class GroupQuery extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value.trim();
}

final groupsProvider = FutureProvider.autoDispose<List<StudyGroup>>((ref) {
  final query = ref.watch(groupQueryProvider);
  return ref.watch(groupsRepositoryProvider).search(query);
});

class GroupsPage extends ConsumerWidget {
  const GroupsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Lerngruppe oder Fach suchen',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) =>
                  ref.read(groupQueryProvider.notifier).setQuery(value),
            ),
          ),
        ),
        groups.when(
          loading: () => const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => SliverFillRemaining(
            hasScrollBody: false,
            child: _ErrorState(
              message: error is ApiError
                  ? error.message
                  : 'Die Lerngruppen konnten nicht geladen werden.',
              onRetry: () => ref.invalidate(groupsProvider),
            ),
          ),
          data: (items) => items.isEmpty
              ? const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('Keine Lerngruppen gefunden.')),
                )
              : SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _GroupCard(group: items[index]),
                  ),
                ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final StudyGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final capacity = group.capacity == null
        ? '${group.members}'
        : '${group.members} / ${group.capacity}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(group.name, style: theme.textTheme.titleMedium),
                ),
                if (group.joined)
                  Chip(
                    label: const Text('Mitglied'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (group.subject != null) ...[
              const SizedBox(height: 4),
              Text(group.subject!, style: theme.textTheme.labelLarge),
            ],
            if (group.description != null && group.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(group.description!, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.people_outline,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(capacity, style: theme.textTheme.bodySmall),
                if (group.isFull) ...[
                  const SizedBox(width: 12),
                  Text(
                    'Voll',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('Erneut versuchen'),
          ),
        ],
      ),
    );
  }
}
