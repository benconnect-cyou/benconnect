import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../data/groups_repository.dart';
import '../domain/group_message.dart';

/// Chatverlauf einer Lerngruppe. Neueste Nachrichten unten, ältere auf Wunsch nachladen.
class GroupChatPage extends ConsumerStatefulWidget {
  const GroupChatPage({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GroupChatPage> createState() => _GroupChatPageState();
}

class _GroupChatPageState extends ConsumerState<GroupChatPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  // Neueste zuerst, wie von der API geliefert.
  List<GroupMessage> _messages = const [];
  String? _nextBefore;
  bool _loading = true;
  bool _loadingOlder = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(groupsRepositoryProvider)
          .messages(widget.groupId);
      if (!mounted) return;
      setState(() {
        _messages = page.messages;
        _nextBefore = page.nextBefore;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiError
            ? error.message
            : 'Der Chat konnte nicht geladen werden.';
      });
    }
  }

  Future<void> _loadOlder() async {
    final before = _nextBefore;
    if (before == null || _loadingOlder) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await ref
          .read(groupsRepositoryProvider)
          .messages(widget.groupId, before: before);
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, ...page.messages];
        _nextBefore = page.nextBefore;
        _loadingOlder = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingOlder = false);
      _snack(error, 'Ältere Nachrichten konnten nicht geladen werden.');
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final saved = await ref
          .read(groupsRepositoryProvider)
          .send(widget.groupId, text);
      if (!mounted) return;
      _input.clear();
      setState(() {
        _messages = [saved, ..._messages];
        _sending = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      _snack(error, 'Die Nachricht konnte nicht gesendet werden.');
    }
  }

  void _snack(Object error, String fallback) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error is ApiError ? error.message : fallback)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _load,
              child: const Text('Erneut versuchen'),
            ),
          ],
        ),
      );
    } else if (_messages.isEmpty) {
      body = const Center(
        child: Text('Noch keine Nachrichten. Schreib die erste!'),
      );
    } else {
      body = ListView.builder(
        reverse: true,
        controller: _scroll,
        padding: const EdgeInsets.all(12),
        itemCount: _messages.length + (_nextBefore != null ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _messages.length) {
            return Center(
              child: TextButton(
                onPressed: _loadingOlder ? null : _loadOlder,
                child: Text(
                  _loadingOlder ? 'Lädt …' : 'Ältere Nachrichten laden',
                ),
              ),
            );
          }
          final m = _messages[index];
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${m.authorName} · ${_formatTime(m.createdAt)}',
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: 2),
                Text(m.text, style: theme.textTheme.bodyMedium),
              ],
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Gruppenchat')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: body),
            Divider(height: 1, color: theme.colorScheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      maxLength: 2000,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Nachricht schreiben',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Senden',
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatTime(DateTime t) {
    final now = DateTime.now();
    final time = '${_two(t.hour)}:${_two(t.minute)}';
    final sameDay =
        t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay ? time : '${_two(t.day)}.${_two(t.month)}. $time';
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
