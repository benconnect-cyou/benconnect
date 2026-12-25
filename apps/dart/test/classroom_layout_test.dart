import 'dart:convert';

import 'package:test/test.dart';

import '../lib/classrooms.dart';

Map<String, dynamic> card(Map<String, dynamic> values) => {
  'visible': true,
  ...values,
};

void main() {
  group('Klassenhomepage: Vorlagen und Karten', () {
    test('Altes Listenformat wird als Pinnwand übernommen', () {
      final result = normalizeClassroomLayout([
        {'type': 'welcome', 'visible': true},
        {'type': 'assignments', 'visible': false},
      ]);
      expect(result?['template'], 'pinnwand');
      expect((result?['cards'] as List).length, 2);
    });

    test('Link- und API-Karten werden mit https-Adresse gespeichert', () {
      final result = normalizeClassroomLayout({
        'template': 'raster',
        'cards': [
          card({
            'type': 'api',
            'title': ' Stundenplan-API ',
            'url': 'https://api.example.org/v1/plan',
            'method': 'get',
            'body': 'Liefert den Stundenplan als JSON.',
          }),
          card({
            'type': 'link',
            'title': 'Lernplattform',
            'url': 'https://lernen.example.org',
          }),
        ],
      });
      expect(result, isNotNull);
      expect(result!['template'], 'raster');
      final cards = result['cards'] as List;
      expect((cards[0] as Map)['method'], 'GET');
      expect((cards[0] as Map)['title'], 'Stundenplan-API');
      expect((cards[1] as Map)['url'], 'https://lernen.example.org');
    });

    test('Unsichere oder ungültige Adressen werden abgewiesen', () {
      final badUrls = [
        'http://example.org',
        'javascript:alert(1)',
        'https://user:secret@example.org',
        'https://',
        'data:text/html,hi',
        '',
      ];
      for (final url in badUrls) {
        expect(
          normalizeClassroomLayout({
            'template': 'pinnwand',
            'cards': [
              card({'type': 'link', 'title': 'Test', 'url': url}),
            ],
          }),
          isNull,
          reason: url,
        );
      }
    });

    test('Ungültige Methode, Vorlage und Karten werden abgewiesen', () {
      expect(
        normalizeClassroomLayout({
          'template': 'pinnwand',
          'cards': [
            card({
              'type': 'api',
              'title': 'X',
              'url': 'https://example.org',
              'method': 'TRACE',
            }),
          ],
        }),
        isNull,
      );
      expect(
        normalizeClassroomLayout({'template': 'galerie', 'cards': <Object>[]}),
        isNull,
      );
      expect(
        normalizeClassroomLayout([
          {'type': 'welcome', 'visible': true},
          {'type': 'welcome', 'visible': true},
        ]),
        isNull,
      );
      expect(
        normalizeClassroomLayout([
          for (var i = 0; i < classroomMaxCards + 1; i++)
            {'type': 'welcome', 'visible': true},
        ]),
        isNull,
      );
      expect(
        normalizeClassroomLayout([
          {'type': 'note', 'visible': true, 'title': '  ', 'body': ''},
        ]),
        isNull,
      );
    });

    test(
      'Gespeicherte Daten ohne gültiges Format fallen auf den Standard zurück',
      () {
        final fallback = parseStoredClassroomLayout('{kaputt');
        expect(fallback['template'], 'pinnwand');
        expect((fallback['cards'] as List).length, 3);
      },
    );
  });

  group('Klassenhomepage: Seitenausgabe', () {
    final layout = jsonEncode({
      'template': 'raster',
      'cards': [
        {
          'type': 'api',
          'visible': true,
          'title': 'Plan <script>',
          'url': 'https://api.example.org/v1',
          'method': 'GET',
          'body': 'Test "x"',
        },
        {
          'type': 'link',
          'visible': true,
          'title': 'Lernen',
          'url': 'https://lernen.example.org',
          'body': '',
        },
        {'type': 'welcome', 'visible': false},
      ],
    });
    final classroom = {
      'id': 'c1',
      'slug': 'klasse-a',
      'name': 'Klasse A',
      'status': 'ACTIVE',
      'description': 'Beschreibung',
      'welcomeText': 'Willkommen',
      'accentColor': '#1756d4',
      'schoolName': 'Schule',
      'schoolYear': '2026/27',
      'role': 'OWNER',
      'homeLayout': layout,
    };

    test('Öffentliche Seite zeigt Link- und API-Karten sicher an', () {
      final html = classroomPublicPage(classroom, '/', const [], const []);
      expect(html, contains('data-template="raster"'));
      expect(html, contains('href="https://lernen.example.org"'));
      expect(
        html,
        contains(
          '<code class="api-endpoint">GET https://api.example.org/v1</code>',
        ),
      );
      expect(html, contains('Plan &lt;script&gt;'));
      expect(html, isNot(contains('Plan <script>')));
      expect(html, isNot(contains('Willkommen</h2>')));
    });

    test('Verwaltungsseite enthält Vorlagenauswahl und Editor-Daten', () {
      final html = classroomManagePage(
        classroom,
        const [],
        const [],
        const [],
        const [],
        null,
      );
      expect(html, contains('name="template" value="raster"'));
      expect(html, contains('data-template="pinnwand"'));
      expect(html, contains('data-type="api"'));
      expect(
        html,
        contains('data-layout="{&quot;template&quot;:&quot;raster&quot;'),
      );
    });
  });
}
