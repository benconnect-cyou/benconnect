import 'dart:convert';

typedef PageData = ({String title, String description});
typedef RenderedPage = ({int status, String html});

typedef Content = Map<String, dynamic>;

String publicBody(
  String key,
  bool en,
  Content content,
  String title,
  String description,
) {
  final language = content[en ? 'en' : 'de'] as Map<String, dynamic>;
  final legal = language['legal'] as Map<String, dynamic>?;
  final legalText = legal?[key] as String?;
  if (legalText != null) {
    return '<div class="stack narrow"><h1>${escape(title)}</h1>'
        '<article class="card legal-text" lang="${en ? 'en' : 'de'}">${escape(legalText)}</article></div>';
  }
  final sections =
      (language['sections'] as Map<String, dynamic>)[key] as List<dynamic>? ??
      [];
  final action = switch (key) {
    'rooms' => ('/dashboard/rooms', en ? 'Find a room' : 'Zur Raumsuche'),
    'schools' => (
      '/dashboard/schools/apply',
      en ? 'Apply for a school workspace' : 'Schule beantragen',
    ),
    'providers' => (
      '/provider/apply',
      en ? 'Become a room provider' : 'Raumpartner werden',
    ),
    _ => null,
  };
  final extra = sections.map((entry) {
    final section = entry as Map<String, dynamic>;
    final link = section['link'] as Map<String, dynamic>?;
    return '<section class="card stack"><h2>${escape(section['heading'] as String)}</h2><p>${escape(section['text'] as String)}</p>${link == null ? '' : '<a href="${escape(link['href'] as String)}">${escape(link['label'] as String)}</a>'}</section>';
  }).join();
  return '<div class="stack narrow"><h1>${escape(title)}</h1><p>${escape(description)}</p>${action == null ? '' : '<a class="button" href="${action.$1}">${escape(action.$2)}</a>'}$extra</div>';
}

String tutorAgreementPage(String document) {
  final blocks = document.trim().split('\n\n');
  final title = blocks.first;
  final body = blocks.skip(1).map((block) {
    if (block.startsWith('§ ')) return '<h2>${escape(block)}</h2>';

    final lines = block.split('\n');
    if (lines.every((line) => line.startsWith('- '))) {
      return '<ul>${lines.map((line) => '<li>${escape(line.substring(2))}</li>').join()}</ul>';
    }
    final numbered = RegExp(r'^\d+\. ');
    if (lines.every(numbered.hasMatch)) {
      return '<ol>${lines.map((line) => '<li>${escape(line.replaceFirst(numbered, ''))}</li>').join()}</ol>';
    }
    return '<p>${escape(block)}</p>';
  }).join();
  return '<article class="stack narrow break" lang="de"><h1>${escape(title)}</h1>$body</article>';
}

String translatePublicLegalDetails(
  String page,
  String translation,
  Map<String, String> german,
) {
  String field(String key, String prefix) => german[key]!
      .split('\n')
      .firstWhere((line) => line.startsWith(prefix))
      .substring(prefix.length)
      .trim();

  final details = {
    'operator': field('imprint', 'Betreiber:'),
    'address': field('imprint', 'Anschrift:'),
    'email': page == 'privacy'
        ? german['privacy']!
              .split('\n')
              .firstWhere((line) => line.contains('@'))
              .trim()
        : field(page, 'E-Mail:'),
  };
  return translation.replaceAllMapped(
    RegExp(r'\{\{([a-z]+)\}\}'),
    (match) => details[match[1]]!,
  );
}

String escape(String value) =>
    const HtmlEscape(HtmlEscapeMode.attribute).convert(value);
String icon(String path) =>
    '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">$path</svg>';
final book = icon(
  '<path d="M12 7v14"/><path d="M3 18V5a2 2 0 0 1 2-2h3a4 4 0 0 1 4 4 4 4 0 0 1 4-4h3a2 2 0 0 1 2 2v13a2 2 0 0 0-2-2h-3a4 4 0 0 0-4 4 4 4 0 0 0-4-4H5a2 2 0 0 0-2 2Z"/>',
);
final layers = icon(
  '<path d="m12 2 9 5-9 5-9-5 9-5Z"/><path d="m3 12 9 5 9-5"/><path d="m3 17 9 5 9-5"/>',
);
final cap = icon(
  '<path d="m2 10 10-5 10 5-10 5-10-5Z"/><path d="M6 12v5c3 2 9 2 12 0v-5"/>',
);
final pin = icon(
  '<path d="M20 10c0 5-8 12-8 12S4 15 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="2"/>',
);
final arrow = icon('<path d="M5 12h14m-7-7 7 7-7 7"/>');
final users = icon(
  '<path d="M16 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="8.5" cy="7" r="4"/><path d="M20 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"/>',
);
final calendar = icon(
  '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M16 3v4M8 3v4M3 10h18"/>',
);
final globe = icon(
  '<circle cx="12" cy="12" r="10"/><path d="M2 12h20M12 2a15 15 0 0 1 0 20M12 2a15 15 0 0 0 0 20"/>',
);

String dashboardShell(String path, bool en, String body) {
  final destinations = <(String, String, String, String)>[
    (
      '/dashboard',
      'Übersicht',
      'Overview',
      icon(
        '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
      ),
    ),
    ('/dashboard/groups', 'Lerngruppen', 'Study groups', users),
    ('/dashboard/schools', 'Meine Schulen', 'My schools', cap),
    ('/dashboard/classrooms', 'Meine Klassen', 'My classes', cap),
    ('/dashboard/rooms', 'Lernräume', 'Study rooms', pin),
    (
      '/dashboard/bookings',
      'Meine Buchungen',
      'My bookings',
      icon('<path d="M8 3h8M8 7h8M6 3H4v18h16V3h-2M8 12h8M8 16h8"/>'),
    ),
    ('/dashboard/calendar', 'Kalender', 'Calendar', calendar),
    (
      '/dashboard/settings',
      'Einstellungen',
      'Settings',
      icon(
        '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .34 1.87l.06.06-2 2-.06-.06A1.7 1.7 0 0 0 15.9 18.5a1.7 1.7 0 0 0-1.6 1.5V21h-2.8v-1a1.7 1.7 0 0 0-1.6-1.5 1.7 1.7 0 0 0-1.84.37L8 18.93l-2-2 .06-.06A1.7 1.7 0 0 0 6.4 15a1.7 1.7 0 0 0-1.5-1.6H4v-2.8h.9A1.7 1.7 0 0 0 6.4 9a1.7 1.7 0 0 0-.34-1.87L6 7.07l2-2 .06.06A1.7 1.7 0 0 0 9.9 5.5 1.7 1.7 0 0 0 11.5 4V3h2.8v1a1.7 1.7 0 0 0 1.6 1.5 1.7 1.7 0 0 0 1.84-.37l.06-.06 2 2-.06.06A1.7 1.7 0 0 0 19.4 9a1.7 1.7 0 0 0 1.5 1.6h.1v2.8h-.1a1.7 1.7 0 0 0-1.5 1.6Z"/>',
      ),
    ),
    (
      '/provider/apply',
      'Raumpartner werden',
      'Become a room provider',
      icon('<path d="M2 12 7 7l4 4 2-2 4 4 5-5M2 17l5-5 4 4 2-2 4 4 5-5"/>'),
    ),
    (
      '/help',
      'Hilfe',
      'Help',
      icon(
        '<circle cx="12" cy="12" r="10"/><path d="M9.5 9a2.5 2.5 0 1 1 4.1 1.9c-1.1.9-1.6 1.2-1.6 2.6M12 17h.01"/>',
      ),
    ),
  ];
  final links = destinations.map((item) {
    final active =
        path == item.$1 ||
        (item.$1 != '/dashboard' && path.startsWith('${item.$1}/'));
    return '<a href="${item.$1}"${active ? ' aria-current="page"' : ''}>${item.$4}${escape(en ? item.$3 : item.$2)}</a>';
  }).join();
  return '''<div class="shell"><details open class="card"><summary>Dashboard</summary>
    <nav aria-label="${en ? 'Dashboard navigation' : 'Dashboard-Navigation'}" class="stack">$links
    </nav>
  </details><div>$body</div></div>''';
}

String home(bool en) =>
    '''
<section class="stack hero">
  <div class="stack">
    <h1>${en ? 'Learn together. Achieve more.' : 'Gemeinsam lernen. Mehr erreichen.'}</h1>
    <p class="muted">${en ? 'Find a study group for your subject and book a free room for your next meeting.' : 'Finde eine Lerngruppe für dein Fach und reserviere einen kostenlosen Raum für euer nächstes Treffen.'}</p>
    <div class="cluster"><a class="button" href="/register">${en ? 'Create an account' : 'Konto erstellen'} $arrow</a><a class="button secondary" href="/lehrer">${en ? 'Become a teacher' : 'Lehrer werden'}</a><a class="button secondary" href="/Tutor">${en ? 'Become a tutor' : 'Tutor werden'}</a></div>
  </div>
  <div class="card preview stack" aria-label="${en ? 'Product preview' : 'Produktvorschau'}">
    <h2>${en ? 'Your study plan' : 'Dein Lernplan'}</h2>
    <details open><summary>$users ${en ? 'Find a study group' : 'Lerngruppe finden'}</summary><p>${en ? 'Search by subject and join a group with places available.' : 'Suche nach einem Unterrichtsfach und tritt einer Gruppe mit freien Plätzen bei.'}</p></details>
    <details><summary>$pin ${en ? 'Book a study room' : 'Lernraum reservieren'}</summary><p>${en ? 'Choose a room and an available time for your meeting.' : 'Wähle einen Raum und einen freigegebenen Zeitraum für euer Treffen.'}</p></details>
    <details><summary>$calendar ${en ? 'View your booking in the calendar' : 'Termin im Kalender sehen'}</summary><p>${en ? 'Confirmed bookings appear in your calendar automatically.' : 'Bestätigte Reservierungen erscheinen automatisch in deinem Kalender.'}</p></details>
  </div>
</section>
<section class="stack"><h2>${en ? 'Studying with BenConnect' : 'So lernst du mit BenConnect'}</h2><div class="grid">
  <article class="card stack"><h3>${en ? 'Study groups' : 'Lerngruppen'}</h3><p>${en ? 'Find a group for your subject or start your own.' : 'Finde eine Gruppe für dein Fach oder erstelle eine eigene.'}</p></article>
  <article class="card stack"><h3>${en ? 'Booking calendar' : 'Buchungskalender'}</h3><p>${en ? 'See confirmed bookings in your dashboard and export them to your calendar app.' : 'Sieh bestätigte Lernraumtermine im Dashboard und exportiere sie für deine Kalender-App.'}</p></article>
  <article class="card stack"><h3>${en ? 'Free study rooms' : 'Kostenlose Lernräume'}</h3><p>${en ? 'Book an available room and keep track of the booking in your calendar.' : 'Reserviere einen freigegebenen Raum und behalte deine Buchung im Kalender im Blick.'}</p></article>
</div></section>
<section class="grid">
  <article class="card stack"><h2>${en ? 'For students' : 'Für Schülerinnen und Schüler'}</h2><p>${en ? 'Organize your study group and check available rooms in one place.' : 'Organisiere deine Lerngruppe und prüfe verfügbare Räume an einem Ort.'}</p></article>
  <article class="card stack"><h2>${en ? 'For schools' : 'Für Schulen'}</h2><p>${en ? 'School administrators manage members and private study groups in their school workspace.' : 'Schuladmins verwalten Mitglieder und interne Lerngruppen im eigenen Schulbereich.'}</p><a href="/schools">${en ? 'Information for schools' : 'Informationen für Schulen'}</a></article>
  <article class="card stack"><h2>${en ? 'For room providers' : 'Für Raumpartner'}</h2><p>${en ? 'Verified organizations can offer free study rooms and check bookings.' : 'Verifizierte Einrichtungen können kostenlos nutzbare Räume bereitstellen und Buchungen prüfen.'}</p><a href="/providers">${en ? 'Information for room providers' : 'Informationen für Raumpartner'}</a></article>
</section>
<section class="stack"><h2>${en ? 'Frequently asked questions' : 'Häufige Fragen'}</h2>
  <details class="card"><summary>${en ? 'How much does a booking cost?' : 'Was kostet eine Reservierung?'}</summary><p>${en ? 'Booking and using any listed study room is free.' : 'Die Reservierung und Nutzung aller angebotenen Lernräume ist kostenlos.'}</p></details>
  <details class="card"><summary>${en ? 'Where can I find my booking reference?' : 'Wo finde ich meine Buchungsnummer?'}</summary><p>${en ? 'Once confirmed, your booking reference appears in the dashboard and in your confirmation email.' : 'Nach der Bestätigung steht die Buchungsnummer im Dashboard und in deiner Bestätigungs-E-Mail.'}</p></details>
</section>
''';

RenderedPage renderPage(
  String path,
  bool en,
  Content content, {
  String? bodyOverride,
  String? titleOverride,
  int? statusOverride,
  bool signedIn = false,
}) {
  final key = path == '/' ? '' : path.replaceFirst(RegExp(r'^/'), '');
  final protected =
      key == 'dashboard' ||
      key.startsWith('dashboard/') ||
      key == 'admin' ||
      key.startsWith('admin/') ||
      key == 'provider' ||
      key.startsWith('provider/') ||
      key.startsWith('api/') ||
      {'login', 'register', 'forgot-password', 'reset-password'}.contains(key);
  final language = content[en ? 'en' : 'de'] as Map<String, dynamic>;
  final page =
      (language['pages'] as Map<String, dynamic>)[key] as List<dynamic>?;
  final status =
      statusOverride ??
      (protected
          ? 503
          : key.isEmpty || page != null
          ? 200
          : 404);
  final title =
      titleOverride ??
      (protected
          ? (en ? 'Feature being migrated' : 'Funktion wird migriert')
          : key.isEmpty
          ? (en
                ? 'Learn together. Achieve more.'
                : 'Gemeinsam lernen. Mehr erreichen.')
          : page == null
          ? (en ? 'Page not found' : 'Seite nicht gefunden')
          : page[0] as String);
  final description = protected
      ? (en
            ? 'This feature is not available in the Dart preview yet.'
            : 'Diese Funktion ist in der Dart-Vorschau noch nicht verfügbar.')
      : page == null
      ? ''
      : page[1] as String;
  final pageBody =
      bodyOverride ??
      (key.isEmpty
          ? home(en)
          : publicBody(key, en, content, title, description));
  final body =
      signedIn &&
          (key == 'dashboard' ||
              key.startsWith('dashboard/') ||
              key == 'provider/apply' ||
              key == 'help')
      ? dashboardShell(path, en, pageBody)
      : pageBody;
  final nav =
      <(String, String, String)>[
            ('/features', en ? 'Features' : 'Funktionen', layers),
            ('/schools', en ? 'Schools' : 'Schulen', cap),
            ('/rooms', en ? 'Study rooms' : 'Lernräume', pin),
          ]
          .map(
            (item) =>
                '<a class="main-nav-link" href="${item.$1}">${item.$3}${escape(item.$2)}</a>',
          )
          .join();
  final footer = <(String, String)>[
    ('/about', en ? 'About' : 'Über uns'),
    ('/providers', en ? 'Room providers' : 'Raumpartner'),
    ('/partners', en ? 'Partners' : 'Partner'),
    ('/contact', en ? 'Contact' : 'Kontakt'),
    ('/help', en ? 'Help' : 'Hilfe'),
    ('/news', en ? 'News' : 'Neuigkeiten'),
    ('/changelog', 'Changelog'),
    ('/security', en ? 'Security' : 'Sicherheit'),
    ('/privacy', en ? 'Privacy policy' : 'Datenschutz'),
    ('/imprint', en ? 'Legal notice' : 'Impressum'),
    ('/terms', en ? 'Terms of use' : 'Nutzungshinweise'),
    ('/tutorenvereinbarung', en ? 'Tutor agreement' : 'Tutorenvereinbarung'),
  ].map((item) => '<a href="${item.$1}">${escape(item.$2)}</a>').join();
  final accountLink = signedIn
      ? '<a class="main-nav-link main-nav-account" href="/dashboard">$arrow Dashboard</a>'
            '${path == '/logout' ? '' : '<form method="post" action="/logout"><button type="submit" class="main-nav-link">${en ? 'Sign out' : 'Abmelden'}</button></form>'}'
      : '<a class="main-nav-link main-nav-account" href="/login">$arrow ${en ? 'Sign in' : 'Anmelden'}</a>';
  final html =
      '''<!doctype html><html lang="${en ? 'en' : 'de'}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escape(title)} · BenConnect</title><script>try{var t=localStorage.getItem("bc-theme");if(t==="light"||t==="dark")document.documentElement.dataset.theme=t}catch(e){}</script><link rel="stylesheet" href="/style.css"></head><body><a class="skip" href="#main">${en ? 'Skip to content' : 'Zum Inhalt'}</a><header class="bar"><div class="wrap cluster"><a href="/" class="brand"><img class="brand-logo" src="/brand/logo.webp" alt="BenConnect" width="2000" height="667"></a><nav class="main-nav" aria-label="${en ? 'Main navigation' : 'Hauptnavigation'}">$nav$accountLink</nav><button type="button" class="button secondary" id="theme-toggle">${en ? 'Dark' : 'Dunkel'}</button><a class="button secondary" href="?lang=${en ? 'de' : 'en'}">$globe ${en ? 'DE' : 'EN'}</a></div></header><main class="wrap" id="main">$body</main><footer><nav class="wrap cluster" aria-label="${en ? 'More pages' : 'Weitere Seiten'}">$footer</nav></footer><script>(function(){var r=document.documentElement,b=document.getElementById("theme-toggle"),en=r.lang==="en";function dark(){return r.dataset.theme?r.dataset.theme==="dark":matchMedia("(prefers-color-scheme: dark)").matches}function show(){b.textContent=dark()?(en?"Light":"Hell"):(en?"Dark":"Dunkel")}b.addEventListener("click",function(){var t=dark()?"light":"dark";r.dataset.theme=t;try{localStorage.setItem("bc-theme",t)}catch(e){}show()});show()})();</script></body></html>''';
  return (status: status, html: html);
}
