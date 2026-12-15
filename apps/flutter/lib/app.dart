import 'dart:io';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api/benconnect_api.dart';

const brand = Color(0xff1756d4);

class BenConnectApp extends StatefulWidget {
  const BenConnectApp({super.key});
  @override
  State<BenConnectApp> createState() => _BenConnectAppState();
}

class _BenConnectAppState extends State<BenConnectApp> {
  final api = BenConnectApi();
  Map<String, dynamic>? user;
  bool loading = true;
  int page = 0;
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      await api.restore();
      final value = await api.session();
      if (mounted) {
        setState(() => user = value);
      }
    } catch (_) {
      // A failed session check leaves the sign-in screen available.
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final apple = Platform.isIOS || Platform.isMacOS;
    final theme = ThemeData(
      useMaterial3: true,
      colorSchemeSeed: brand,
      brightness: MediaQuery.platformBrightnessOf(context),
      scaffoldBackgroundColor: MediaQuery.platformBrightnessOf(context) == Brightness.dark
          ? const Color(0xff101723) : const Color(0xfff8fafc),
    );
    return MaterialApp(
      title: 'BenConnect',
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : user == null
              ? SignInPage(api: api, onSignedIn: (value) => setState(() => user = value))
              : LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 700;
                  final content = switch (page) {
                    0 => DashboardPage(api: api, user: user!, onNavigate: (index) => setState(() => page = index)),
                    1 => GroupsPage(api: api),
                    2 => RoomsPage(api: api),
                    3 => BookingsPage(api: api),
                    _ => SettingsPage(api: api, user: user!, onSignedOut: () => setState(() { user = null; page = 0; })),
                  };
                  final destinations = <NavigationDestination>[
                    const NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Start'),
                    const NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Gruppen'),
                    const NavigationDestination(icon: Icon(Icons.meeting_room_outlined), label: 'Räume'),
                    const NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Buchungen'),
                    const NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Einstellungen'),
                  ];
                  if (wide) {
                    return Scaffold(body: Row(children: [
                      NavigationRail(
                        selectedIndex: page,
                        onDestinationSelected: (index) => setState(() => page = index),
                        labelType: NavigationRailLabelType.all,
                        destinations: destinations.map((item) => NavigationRailDestination(
                          icon: item.icon, label: Text(item.label))).toList(),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: content),
                    ]));
                  }
                  return Scaffold(
                    body: content,
                    bottomNavigationBar: apple && Platform.isIOS
                        ? CupertinoTabBar(
                            currentIndex: page,
                            onTap: (index) => setState(() => page = index),
                            items: destinations.map((item) => BottomNavigationBarItem(
                              icon: item.icon, label: item.label)).toList(),
                          )
                        : NavigationBar(
                            selectedIndex: page,
                            onDestinationSelected: (index) => setState(() => page = index),
                            destinations: destinations,
                          ),
                  );
                }),
    );
  }
}

class SignInPage extends StatefulWidget {
  const SignInPage({required this.api, required this.onSignedIn, super.key});
  final BenConnectApi api;
  final ValueChanged<Map<String, dynamic>> onSignedIn;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }
  Future<void> submit() async {
    setState(() { busy = true; error = null; });
    try {
      final user = await widget.api.signIn(email.text, password.text);
      if (mounted) {
        widget.onSignedIn(user);
      }
    } catch (cause) {
      if (mounted) {
        setState(() => error = message(cause));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
        const Icon(Icons.hub_rounded, color: brand, size: 56),
        const SizedBox(height: 16),
        Text('BenConnect', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text('Melde dich mit deinem bestehenden BenConnect-Konto an.', textAlign: TextAlign.center),
        const SizedBox(height: 32),
        TextField(controller: email, keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'E-Mail', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: password, obscureText: true,
          autofillHints: const [AutofillHints.password], onSubmitted: (_) => submit(),
          decoration: const InputDecoration(labelText: 'Passwort', border: OutlineInputBorder())),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 20),
        FilledButton(onPressed: busy ? null : submit,
          child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Anmelden')),
        const SizedBox(height: 20),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          for (final entry in const [
            ('Impressum', 'imprint'),
            ('Datenschutz', 'privacy'),
            ('Nutzungsbedingungen', 'terms'),
          ])
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => LegalPage(title: entry.$1, document: entry.$2),
              )),
              child: Text(entry.$1),
            ),
        ]),
      ]),
    )),
  );
}

String message(Object cause) {
  if (cause is ApiException) {
    return switch (cause.code) {
      'offline' => 'Keine Internetverbindung.',
      'timeout' => 'Die Verbindung hat zu lange gedauert.',
      'unauthenticated' => 'Bitte melde dich erneut an.',
      'invalid_origin' => 'Der Server hat die Anfrage abgelehnt.',
      'room_unavailable' || 'booking_conflict' => 'Dieser Zeitraum ist nicht mehr frei.',
      'full' => 'Diese Gruppe ist voll.',
      'invalid_group' => 'Bitte prüfe Name, Fach, Beschreibung und Anzahl der Plätze.',
      'guardianEmail' => 'Bitte gib eine gültige E-Mail-Adresse eines Sorgeberechtigten an.',
      'mailUnavailable' => 'Die Zustimmungs-E-Mail konnte nicht versendet werden. Bitte versuche es später erneut.',
      'exists' => 'Für dein Konto liegt bereits eine Tutor-Bewerbung vor.',
      'invalid' => 'Bitte prüfe Geburtsdatum und Zustimmungen.',
      _ => 'Anfrage fehlgeschlagen (${cause.code}).',
    };
  }
  return 'Die Anfrage ist fehlgeschlagen.';
}

class DataPanel extends StatelessWidget {
  const DataPanel({required this.future, required this.builder, super.key});
  final Future<List<Map<String, dynamic>>> future;
  final Widget Function(List<Map<String, dynamic>>) builder;
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(message(snapshot.error!))));
      }
      return builder(snapshot.data ?? []);
    },
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({required this.api, required this.user, required this.onNavigate, super.key});
  final BenConnectApi api;
  final Map<String, dynamic> user;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) => SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
    Text('Hallo, ${user['name'] ?? ''}', style: Theme.of(context).textTheme.headlineMedium),
    const SizedBox(height: 8),
    const Text('Dein Lernort auf einen Blick'),
    const SizedBox(height: 24),
    Wrap(spacing: 12, runSpacing: 12, children: [
      ActionChip(avatar: const Icon(Icons.groups_outlined), label: const Text('Lerngruppen'), onPressed: () => onNavigate(1)),
      ActionChip(avatar: const Icon(Icons.meeting_room_outlined), label: const Text('Raum finden'), onPressed: () => onNavigate(2)),
      ActionChip(avatar: const Icon(Icons.calendar_month_outlined), label: const Text('Buchungen'), onPressed: () => onNavigate(3)),
    ]),
    const SizedBox(height: 28),
    Text('Deine nächsten Buchungen', style: Theme.of(context).textTheme.titleLarge),
    SizedBox(height: 220, child: DataPanel(future: api.bookings(), builder: (items) {
      final upcoming = items.where((item) => DateTime.tryParse('${item['start']}')?.isAfter(DateTime.now()) == true).take(3).toList();
      if (upcoming.isEmpty) {
        return const Center(child: Text('Keine anstehenden Buchungen.'));
      }
      return ListView(children: upcoming.map((item) => ListTile(
        leading: const Icon(Icons.event_available),
        title: Text('${item['roomName'] ?? 'Raum'}'),
        subtitle: Text(formatDate(item['start'])),
      )).toList());
    })),
  ]));
}

String formatDate(Object? value) {
  final date = DateTime.tryParse('$value')?.toLocal();
  if (date == null) {
    return '';
  }
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

class GroupsPage extends StatefulWidget {
  const GroupsPage({required this.api, super.key});
  final BenConnectApi api;
  @override
  State<GroupsPage> createState() => _GroupsPageState();
}
class _GroupsPageState extends State<GroupsPage> {
  String query = '';
  int revision = 0;
  Future<void> deleteGroup(Map<String, dynamic> group) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Lerngruppe löschen?'),
      content: Text('„${group['name']}“ und alle Mitgliedschaften werden dauerhaft gelöscht.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Löschen')),
      ],
    ));
    if (confirmed != true || !mounted) return;
    try {
      await widget.api.deleteGroup('${group['id']}');
      if (mounted) setState(() => revision++);
    } catch (cause) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message(cause))));
    }
  }
  Future<void> createGroup() async {
    final created = await showDialog<bool>(context: context,
      builder: (_) => GroupCreateDialog(api: widget.api));
    if (created == true && mounted) setState(() => revision++);
  }
  @override
  Widget build(BuildContext context) => SafeArea(child: Column(children: [
    Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Lerngruppen', style: Theme.of(context).textTheme.headlineMedium)),
        IconButton(tooltip: 'Gruppe erstellen', onPressed: createGroup, icon: const Icon(Icons.add)),
      ]),
      const SizedBox(height: 16),
      TextField(onSubmitted: (value) => setState(() => query = value),
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Gruppen suchen', border: OutlineInputBorder())),
    ])),
    Expanded(child: DataPanel(key: ValueKey('$query-$revision'), future: widget.api.groups(query), builder: (items) {
      if (items.isEmpty) {
        return const Center(child: Text('Keine Gruppen gefunden.'));
      }
      return ListView.builder(itemCount: items.length, itemBuilder: (context, index) {
        final item = items[index];
        final joined = item['joined'] == true;
        return Card(margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6), child: ListTile(
          title: Text('${item['name'] ?? ''}'),
          subtitle: Text('${item['subject'] ?? ''} · ${item['members'] ?? 0}/${item['capacity'] ?? 0} Mitglieder\n${item['description'] ?? ''}'),
          isThreeLine: true,
          trailing: item['owner'] == true ? PopupMenuButton<String>(
            tooltip: 'Gruppenaktionen',
            onSelected: (action) { if (action == 'delete') deleteGroup(item); },
            itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Gruppe löschen'))],
          ) : TextButton(onPressed: () async {
            try {
              await widget.api.changeMembership('${item['id']}', !joined);
              if (context.mounted) {
                setState(() => revision++);
              }
            } catch (cause) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message(cause))));
              }
            }
          }, child: Text(joined ? 'Verlassen' : 'Beitreten')),
        ));
      });
    })),
  ]));
}

class GroupCreateDialog extends StatefulWidget {
  const GroupCreateDialog({required this.api, super.key});
  final BenConnectApi api;
  @override
  State<GroupCreateDialog> createState() => _GroupCreateDialogState();
}

class _GroupCreateDialogState extends State<GroupCreateDialog> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final subject = TextEditingController();
  final description = TextEditingController();
  final capacity = TextEditingController(text: '10');
  bool busy = false;
  String? error;

  @override
  void dispose() {
    name.dispose(); subject.dispose(); description.dispose(); capacity.dispose();
    super.dispose();
  }

  String? lengthError(String? value, int min, int max) {
    final length = (value ?? '').trim().length;
    return length < min || length > max ? '$min bis $max Zeichen erforderlich' : null;
  }

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() { busy = true; error = null; });
    try {
      await widget.api.createGroup({
        'name': name.text.trim(), 'subject': subject.text.trim(),
        'description': description.text.trim(), 'capacity': int.parse(capacity.text),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (cause) {
      if (mounted) setState(() => error = message(cause));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Lerngruppe erstellen'),
    content: SizedBox(width: 420, child: SingleChildScrollView(child: Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: name, maxLength: 80,
          decoration: const InputDecoration(labelText: 'Name', helperText: 'Mindestens 3 Zeichen'),
          validator: (value) => lengthError(value, 3, 80)),
        TextFormField(controller: subject, maxLength: 60,
          decoration: const InputDecoration(labelText: 'Fach', helperText: 'Mindestens 2 Zeichen'),
          validator: (value) => lengthError(value, 2, 60)),
        TextFormField(controller: description, maxLength: 1000, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Beschreibung', helperText: 'Mindestens 10 Zeichen'),
          validator: (value) => lengthError(value, 10, 1000)),
        TextFormField(controller: capacity, keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Plätze', helperText: '2 bis 50'),
          validator: (value) {
            final count = int.tryParse(value ?? '');
            return count == null || count < 2 || count > 50 ? '2 bis 50 Plätze erforderlich' : null;
          }),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ]),
    ))),
    actions: [
      TextButton(onPressed: busy ? null : () => Navigator.pop(context, false), child: const Text('Abbrechen')),
      FilledButton(onPressed: busy ? null : submit,
        child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Erstellen')),
    ],
  );
}

class RoomsPage extends StatefulWidget {
  const RoomsPage({required this.api, super.key});
  final BenConnectApi api;
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}
class _RoomsPageState extends State<RoomsPage> {
  String query = '';
  int revision = 0;
  @override
  Widget build(BuildContext context) => SafeArea(child: Column(children: [
    Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Lernräume', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      TextField(onSubmitted: (value) => setState(() => query = value),
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Ort oder Raum suchen', border: OutlineInputBorder())),
    ])),
    Expanded(child: DataPanel(key: ValueKey('$query-$revision'), future: widget.api.rooms(query), builder: (items) {
      if (items.isEmpty) {
        return const Center(child: Text('Keine Räume gefunden.'));
      }
      return ListView.builder(itemCount: items.length, itemBuilder: (context, index) {
        final item = items[index];
        final provider = item['provider'] is Map ? (item['provider'] as Map)['name'] : '';
        return Card(margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6), child: ListTile(
          leading: const Icon(Icons.meeting_room_outlined),
          title: Text('${item['name'] ?? ''}'),
          subtitle: Text('${item['location'] ?? ''} · $provider\nBis zu ${item['capacity'] ?? '?'} Personen'),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RoomDetailPage(api: widget.api, room: item)));
            if (context.mounted) {
              setState(() => revision++);
            }
          },
        ));
      });
    })),
  ]));
}

class RoomDetailPage extends StatefulWidget {
  const RoomDetailPage({required this.api, required this.room, super.key});
  final BenConnectApi api;
  final Map<String, dynamic> room;
  @override
  State<RoomDetailPage> createState() => _RoomDetailPageState();
}
class _RoomDetailPageState extends State<RoomDetailPage> {
  int? selected;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final windows = (widget.room['availability'] as List? ?? []).whereType<Map>().toList();
    return Scaffold(appBar: AppBar(title: Text('${widget.room['name']}')), body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('${widget.room['location'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Text('Kapazität: ${widget.room['capacity'] ?? '?'} · Zugang: ${widget.room['access'] ?? ''}'),
      const SizedBox(height: 24),
      Text('Verfügbare Zeitfenster', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      if (windows.isEmpty) const Text('Aktuell sind keine Zeitfenster veröffentlicht.'),
      for (var index = 0; index < windows.length; index++)
        RadioListTile<int>(
          title: Text(formatDate(windows[index]['start'])),
          subtitle: Text('Bis ${formatDate(windows[index]['end'])}'),
          value: index, groupValue: selected,
          onChanged: (value) => setState(() => selected = value),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: selected == null || busy ? null : () async {
        final start = DateTime.tryParse('${windows[selected!]['start']}')?.toUtc();
        final windowEnd = DateTime.tryParse('${windows[selected!]['end']}')?.toUtc();
        if (start == null || windowEnd == null) {
          return;
        }
        final end = start.add(const Duration(hours: 1));
        if (end.isAfter(windowEnd)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Das Zeitfenster ist kürzer als eine Stunde.')));
          return;
        }
        setState(() => busy = true);
        try {
          await widget.api.createBooking({
            'roomId': widget.room['id'], 'requestKey': randomUuid(),
            'start': start.toIso8601String(), 'end': end.toIso8601String(), 'attendees': 1,
          });
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buchung bestätigt.')));
            Navigator.of(context).pop();
          }
        } catch (cause) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message(cause))));
          }
        } finally {
          if (mounted) {
            setState(() => busy = false);
          }
        }
      }, child: const Text('Eine Stunde kostenlos buchen')),
    ]));
  }
}

String randomUuid() {
  final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class BookingsPage extends StatefulWidget {
  const BookingsPage({required this.api, super.key});
  final BenConnectApi api;
  @override
  State<BookingsPage> createState() => _BookingsPageState();
}
class _BookingsPageState extends State<BookingsPage> {
  int revision = 0;
  @override
  Widget build(BuildContext context) => SafeArea(child: Column(children: [
    Padding(padding: const EdgeInsets.all(20), child: Row(children: [
      Expanded(child: Text('Buchungen', style: Theme.of(context).textTheme.headlineMedium)),
      IconButton(tooltip: 'Aktualisieren', icon: const Icon(Icons.refresh), onPressed: () => setState(() => revision++)),
    ])),
    Expanded(child: DataPanel(key: ValueKey(revision), future: widget.api.bookings(), builder: (items) {
      if (items.isEmpty) {
        return const Center(child: Text('Du hast noch keine Buchungen.'));
      }
      return ListView.builder(itemCount: items.length, itemBuilder: (context, index) {
        final item = items[index];
        final cancellable = item['status'] == 'CONFIRMED' &&
            (DateTime.tryParse('${item['start']}')?.isAfter(DateTime.now()) ?? false);
        return Card(margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6), child: ListTile(
          title: Text('${item['roomName'] ?? 'Raum'}'),
          subtitle: Text('${formatDate(item['start'])} · ${item['status'] ?? ''}\n${item['location'] ?? ''}'),
          isThreeLine: true,
          trailing: cancellable ? TextButton(onPressed: () async {
            try {
              await widget.api.cancelBooking('${item['id']}');
              if (context.mounted) {
                setState(() => revision++);
              }
            } catch (cause) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message(cause))));
              }
            }
          }, child: const Text('Stornieren')) : null,
        ));
      });
    })),
  ]));
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.api, required this.user, required this.onSignedOut, super.key});
  final BenConnectApi api;
  final Map<String, dynamic> user;
  final VoidCallback onSignedOut;
  @override
  Widget build(BuildContext context) => SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
    Text('Einstellungen', style: Theme.of(context).textTheme.headlineMedium),
    const SizedBox(height: 20),
    ListTile(leading: const Icon(Icons.person_outline), title: Text('${user['name'] ?? ''}'), subtitle: Text('${user['email'] ?? ''}')),
    const Divider(),
    ListTile(leading: const Icon(Icons.language), title: const Text('API'), subtitle: Text(api.baseUrl.toString())),
    const ListTile(leading: Icon(Icons.info_outline), title: Text('Version'), subtitle: Text('0.1.0+1')),
    ListTile(
      leading: const Icon(Icons.school_outlined),
      title: const Text('Als Tutor bewerben'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TutorApplicationPage(api: api, initialName: '${user['name'] ?? ''}'),
      )),
    ),
    const Divider(),
    for (final entry in const [
      ('Impressum', 'imprint'),
      ('Datenschutzerklärung', 'privacy'),
      ('Nutzungsbedingungen', 'terms'),
    ])
      ListTile(
        title: Text(entry.$1),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => LegalPage(title: entry.$1, document: entry.$2),
        )),
      ),
    const SizedBox(height: 20),
    OutlinedButton.icon(onPressed: () async {
      try { await api.signOut(); } catch (_) { /* Local credentials are always cleared. */ }
      onSignedOut();
    }, icon: const Icon(Icons.logout), label: const Text('Abmelden')),
  ]));
}

class TutorApplicationPage extends StatefulWidget {
  const TutorApplicationPage({required this.api, this.initialName = '', super.key});
  final BenConnectApi api;
  final String initialName;
  @override
  State<TutorApplicationPage> createState() => _TutorApplicationPageState();
}

class _TutorApplicationPageState extends State<TutorApplicationPage> {
  final guardianEmail = TextEditingController();
  final responsibilityName = TextEditingController();
  late final Future<String> responsibilityText;
  final guardianFocus = FocusNode();
  DateTime? birthDate;
  bool acceptTerms = false;
  bool acceptAgreement = false;
  bool acceptResponsibility = false;
  bool busy = false;
  String? error;
  String? result;

  @override
  void initState() {
    super.initState();
    responsibilityName.text = widget.initialName;
    responsibilityText = rootBundle.loadString('assets/legal/de/tutor_responsibility.txt');
  }

  @override
  void dispose() { guardianEmail.dispose(); responsibilityName.dispose(); guardianFocus.dispose(); super.dispose(); }

  bool get under18 {
    if (birthDate == null) return false;
    final today = DateTime.now();
    final eighteenth = DateTime(birthDate!.year + 18, birthDate!.month, birthDate!.day);
    return today.isBefore(eighteenth);
  }

  Future<void> submit() async {
    if (birthDate == null || !acceptTerms || !acceptAgreement || !acceptResponsibility) {
      setState(() => error = 'Bitte wähle dein Geburtsdatum und bestätige alle Vereinbarungen.');
      return;
    }
    if (!RegExp(r'^\S+(?:\s+\S+)+$').hasMatch(responsibilityName.text.trim())) {
      setState(() => error = 'Bitte gib deinen Vor- und Nachnamen an.');
      return;
    }
    if (under18 && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(guardianEmail.text.trim())) {
      setState(() => error = 'Bitte gib eine gültige E-Mail-Adresse eines Sorgeberechtigten an.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      final date = birthDate!;
      final value = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final outcome = await widget.api.applyAsTutor(
        birthDate: value, responsibilityName: responsibilityName.text.trim(),
        guardianEmail: under18 ? guardianEmail.text.trim() : null);
      if (mounted) setState(() => result = outcome);
    } catch (cause) {
      if (mounted) setState(() => error = message(cause));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Als Tutor bewerben')),
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        if (result != null) ...[
          const Icon(Icons.check_circle_outline, size: 48, color: brand),
          const SizedBox(height: 12),
          Text(result == 'sent'
              ? 'Die Zustimmungsanfrage wurde per E-Mail verschickt.'
              : 'Deine Bewerbung liegt der Verwaltung zur Prüfung vor.',
            textAlign: TextAlign.center),
        ] else ...[
          Text('Tutor-Bewerbung', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text('Für Minderjährige ist die Zustimmung eines Sorgeberechtigten erforderlich.'),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: busy ? null : () async {
              final now = DateTime.now();
              final selected = await showDatePicker(context: context,
                initialDate: birthDate ?? DateTime(now.year - 16, now.month, now.day),
                firstDate: DateTime(now.year - 120), lastDate: now);
              if (selected != null && mounted) {
                setState(() => birthDate = selected);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && under18) guardianFocus.requestFocus();
                });
              }
            },
            icon: const Icon(Icons.cake_outlined),
            label: Text(birthDate == null ? 'Geburtsdatum wählen' : formatDate(birthDate)),
          ),
          if (under18) ...[
            const SizedBox(height: 16),
            TextField(controller: guardianEmail, focusNode: guardianFocus,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'E-Mail eines Sorgeberechtigten', border: OutlineInputBorder())),
          ],
          const SizedBox(height: 20),
          CheckboxListTile(value: acceptTerms, onChanged: busy ? null : (value) => setState(() => acceptTerms = value ?? false),
            title: const Text('Ich akzeptiere die Nutzungsbedingungen.'), controlAffinity: ListTileControlAffinity.leading),
          TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const LegalPage(title: 'Nutzungsbedingungen', document: 'terms'))),
            child: const Text('Nutzungsbedingungen lesen')),
          CheckboxListTile(value: acceptAgreement, onChanged: busy ? null : (value) => setState(() => acceptAgreement = value ?? false),
            title: const Text('Ich akzeptiere die Tutorenvereinbarung.'), controlAffinity: ListTileControlAffinity.leading),
          TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const LegalPage(title: 'Tutorenvereinbarung', document: 'tutor_agreement'))),
            child: const Text('Tutorenvereinbarung lesen')),
          const SizedBox(height: 12),
          Text('Zustimmung zur Übernahme der Tutorenverantwortung',
            style: Theme.of(context).textTheme.titleLarge),
          FutureBuilder<String>(future: responsibilityText,
            builder: (context, snapshot) => snapshot.hasData
              ? SelectableText(snapshot.data!)
              : const CircularProgressIndicator()),
          const SizedBox(height: 12),
          TextField(controller: responsibilityName,
            decoration: const InputDecoration(labelText: 'Vor- und Nachname', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          Text('Datum: ${DateTime.now().day.toString().padLeft(2, '0')}.${DateTime.now().month.toString().padLeft(2, '0')}.${DateTime.now().year} (wird beim Absenden gespeichert)'),
          CheckboxListTile(value: acceptResponsibility,
            onChanged: busy ? null : (value) => setState(() => acceptResponsibility = value ?? false),
            title: const Text('Ich akzeptiere die Tutorenvereinbarung und übernehme die darin geregelten Aufsichts- und Sorgfaltspflichten.'),
            controlAffinity: ListTileControlAffinity.leading),
          if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 12),
          FilledButton(onPressed: busy ? null : submit,
            child: busy ? const CircularProgressIndicator() : const Text('Bewerbung abschicken')),
        ],
      ]),
    ))),
  );
}

class LegalPage extends StatelessWidget {
  const LegalPage({required this.title, required this.document, super.key});
  final String title;
  final String document;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: FutureBuilder<String>(
      future: rootBundle.loadString('assets/legal/de/$document.txt'),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Text konnte nicht geladen werden.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return SafeArea(child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SelectableText(snapshot.data!),
        ));
      },
    ),
  );
}
