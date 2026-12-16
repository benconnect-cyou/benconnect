import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../data/rooms_repository.dart';
import '../domain/study_room.dart';

final roomQueryProvider = NotifierProvider<RoomQuery, String>(RoomQuery.new);

class RoomQuery extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value.trim();
}

final roomsProvider = FutureProvider.autoDispose<List<StudyRoom>>((ref) {
  final query = ref.watch(roomQueryProvider);
  return ref.watch(roomsRepositoryProvider).search(query);
});

class RoomsPage extends ConsumerWidget {
  const RoomsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rooms = ref.watch(roomsProvider);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Raum oder Ort suchen',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) =>
                  ref.read(roomQueryProvider.notifier).setQuery(value),
            ),
          ),
        ),
        rooms.when(
          loading: () => const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(
                error is ApiError
                    ? error.message
                    : 'Die Räume konnten nicht geladen werden.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (items) => items.isEmpty
              ? const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('Keine Räume gefunden.')),
                )
              : SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _RoomCard(room: items[index]),
                  ),
                ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room});

  final StudyRoom room;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slots = room.nextSlots
        .map(
          (time) =>
              '${_two(time.day)}.${_two(time.month)}. ${_two(time.hour)}:${_two(time.minute)}',
        )
        .join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(room.name, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              [
                room.location,
                room.providerName,
              ].where((s) => s != null && s.isNotEmpty).join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              slots.isEmpty
                  ? 'Aktuell keine freien Zeiten'
                  : 'Nächste freie Zeiten: $slots',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
