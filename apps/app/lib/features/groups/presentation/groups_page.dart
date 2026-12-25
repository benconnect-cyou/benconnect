import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../data/groups_repository.dart';
import '../domain/group_invitation.dart';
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

final groupInvitationsProvider =
    FutureProvider.autoDispose<List<GroupInvitation>>((ref) {
      return ref.watch(groupsRepositoryProvider).invitations();
    });

String _errorText(Object error, String fallback) =>
    error is ApiError ? error.message : fallback;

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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Lerngruppe oder Fach suchen',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      ref.read(groupQueryProvider.notifier).setQuery(value),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _showCreateDialog(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Neue Lerngruppe'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _showJoinByLinkDialog(context, ref),
                  icon: const Icon(Icons.link),
                  label: const Text('Mit Einladungslink beitreten'),
                ),
              ],
            ),
          ),
        ),
        const SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(child: _InvitationsSection()),
        ),
        groups.when(
          loading: () => const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => SliverFillRemaining(
            hasScrollBody: false,
            child: _ErrorState(
              message: _errorText(
                error,
                'Die Lerngruppen konnten nicht geladen werden.',
              ),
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

Future<void> _showJoinByLinkDialog(BuildContext context, WidgetRef ref) async {
  final joined = await showDialog<bool>(
    context: context,
    builder: (_) => const _JoinByLinkDialog(),
  );
  if (joined == true) {
    ref.invalidate(groupsProvider);
  }
}

Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
  final created = await showDialog<bool>(
    context: context,
    builder: (_) => const _CreateGroupDialog(),
  );
  if (created == true) {
    ref.invalidate(groupsProvider);
  }
}

class _CreateGroupDialog extends ConsumerStatefulWidget {
  const _CreateGroupDialog();

  @override
  ConsumerState<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends ConsumerState<_CreateGroupDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _subject = TextEditingController();
  final _description = TextEditingController();
  double _capacity = 6;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(groupsRepositoryProvider)
          .create(
            name: _name.text,
            description: _description.text,
            subject: _subject.text,
            capacity: _capacity.round(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _errorText(
            error,
            'Die Lerngruppe konnte nicht erstellt werden.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Neue Lerngruppe'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Mindestens 3 Zeichen'
                      : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _subject,
                  decoration: const InputDecoration(labelText: 'Fach'),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Mindestens 2 Zeichen'
                      : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _description,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Beschreibung'),
                  validator: (v) => (v == null || v.trim().length < 10)
                      ? 'Mindestens 10 Zeichen'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Plätze: ${_capacity.round()}'),
                    Expanded(
                      child: Slider(
                        value: _capacity,
                        min: 2,
                        max: 50,
                        divisions: 48,
                        onChanged: _saving
                            ? null
                            : (v) => setState(() => _capacity = v),
                      ),
                    ),
                  ],
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Speichern …' : 'Erstellen'),
        ),
      ],
    );
  }
}

class _GroupCard extends ConsumerStatefulWidget {
  const _GroupCard({required this.group});

  final StudyGroup group;

  @override
  ConsumerState<_GroupCard> createState() => _GroupCardState();
}

class _GroupCardState extends ConsumerState<_GroupCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String fallback) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(groupsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_errorText(error, fallback))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lerngruppe löschen?'),
        content: Text(
          '„${widget.group.name}“ und alle Mitgliedschaften werden entfernt. '
          'Nur die Eigentümerin oder der Eigentümer kann das.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run(
        () => ref.read(groupsRepositoryProvider).delete(widget.group.id),
        'Die Lerngruppe konnte nicht gelöscht werden.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final theme = Theme.of(context);
    final repo = ref.read(groupsRepositoryProvider);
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
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!group.joined)
                  FilledButton(
                    onPressed: _busy || group.isFull
                        ? null
                        : () => _run(
                            () => repo.join(group.id),
                            'Beitritt fehlgeschlagen.',
                          ),
                    child: const Text('Beitreten'),
                  ),
                if (group.owner)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => showDialog<void>(
                            context: context,
                            builder: (_) => _InviteDialog(group: group),
                          ),
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text('Einladen'),
                  ),
                if (group.joined) ...[
                  FilledButton.tonalIcon(
                    onPressed: _busy
                        ? null
                        : () => context.go('/groups/${group.id}/chat'),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Chat'),
                  ),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => repo.leave(group.id),
                            'Austritt fehlgeschlagen.',
                          ),
                    child: const Text('Verlassen'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _confirmDelete,
                    child: Text(
                      'Löschen',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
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

class _InvitationsSection extends ConsumerWidget {
  const _InvitationsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitations = ref.watch(groupInvitationsProvider);
    return invitations.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Einladungen',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final invitation in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _InvitationCard(invitation: invitation),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _InvitationCard extends ConsumerStatefulWidget {
  const _InvitationCard({required this.invitation});

  final GroupInvitation invitation;

  @override
  ConsumerState<_InvitationCard> createState() => _InvitationCardState();
}

class _InvitationCardState extends ConsumerState<_InvitationCard> {
  bool _busy = false;

  Future<void> _respond({required bool accept}) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(groupsRepositoryProvider)
          .respondToInvitation(widget.invitation.id, accept: accept);
      ref.invalidate(groupInvitationsProvider);
      ref.invalidate(groupsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _errorText(
                error,
                'Die Einladung konnte nicht beantwortet werden.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invitation = widget.invitation;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(invitation.groupName, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '${invitation.subject} · von ${invitation.inviterName}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: _busy ? null : () => _respond(accept: true),
                  child: const Text('Annehmen'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _respond(accept: false),
                  child: const Text('Ablehnen'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InviteDialog extends ConsumerStatefulWidget {
  const _InviteDialog({required this.group});

  final StudyGroup group;

  @override
  ConsumerState<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends ConsumerState<_InviteDialog> {
  final _query = TextEditingController();
  final _invitedIds = <String>{};
  List<InviteCandidate> _candidates = const [];
  int _searchSeq = 0;
  bool _searching = false;
  bool _working = false;
  String? _error;
  String? _link;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search(String value) async {
    final query = value.trim();
    final seq = ++_searchSeq;
    if (query.length < 3) {
      setState(() {
        _candidates = const [];
        _error = null;
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final items = await ref
          .read(groupsRepositoryProvider)
          .inviteCandidates(widget.group.id, query);
      if (mounted && seq == _searchSeq) setState(() => _candidates = items);
    } catch (error) {
      if (mounted && seq == _searchSeq) {
        setState(
          () => _error = _errorText(error, 'Die Suche ist fehlgeschlagen.'),
        );
      }
    } finally {
      if (mounted && seq == _searchSeq) setState(() => _searching = false);
    }
  }

  Future<void> _invite(InviteCandidate candidate) async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await ref
          .read(groupsRepositoryProvider)
          .invite(widget.group.id, candidate.id);
      if (mounted) setState(() => _invitedIds.add(candidate.id));
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = _errorText(
            error,
            'Die Einladung konnte nicht gesendet werden.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _createLink() async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final link = await ref
          .read(groupsRepositoryProvider)
          .createInviteLink(widget.group.id);
      if (mounted) setState(() => _link = link);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = _errorText(
            error,
            'Der Einladungslink konnte nicht erstellt werden.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _link!));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Einladungslink kopiert.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text('„${widget.group.name}“ einladen'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _query,
                decoration: const InputDecoration(
                  labelText: 'Name (mindestens 3 Zeichen)',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _search,
              ),
              if (_searching) const LinearProgressIndicator(),
              for (final candidate in _candidates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(candidate.name),
                  trailing:
                      candidate.invited || _invitedIds.contains(candidate.id)
                      ? const Text('Eingeladen')
                      : TextButton(
                          onPressed: _working ? null : () => _invite(candidate),
                          child: const Text('Einladen'),
                        ),
                ),
              const Divider(height: 32),
              Text('Einladungslink', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                'Der Link funktioniert für eine Person und gilt, bis er verwendet wird.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (_link == null)
                OutlinedButton.icon(
                  onPressed: _working ? null : _createLink,
                  icon: const Icon(Icons.link),
                  label: const Text('Link erstellen'),
                )
              else ...[
                SelectableText(_link!, style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _copyLink,
                  icon: const Icon(Icons.copy),
                  label: const Text('Link kopieren'),
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Schließen'),
        ),
      ],
    );
  }
}

class _JoinByLinkDialog extends ConsumerStatefulWidget {
  const _JoinByLinkDialog();

  @override
  ConsumerState<_JoinByLinkDialog> createState() => _JoinByLinkDialogState();
}

class _JoinByLinkDialogState extends ConsumerState<_JoinByLinkDialog> {
  final _link = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = inviteTokenFromLink(_link.text);
    if (token == null) {
      setState(() => _error = 'Bitte einen gültigen Einladungslink eingeben.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(groupsRepositoryProvider).redeemInviteLink(token);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _errorText(
            error,
            'Der Einladungslink ist ungültig oder bereits verwendet.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mit Einladungslink beitreten'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _link,
              decoration: const InputDecoration(labelText: 'Einladungslink'),
              enabled: !_saving,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Beitreten …' : 'Beitreten'),
        ),
      ],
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
