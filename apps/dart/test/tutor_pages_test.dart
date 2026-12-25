import 'package:test/test.dart';

import '../lib/tutor_pages.dart';

void main() {
  test('Tutor-Seiten: Slug-Regeln entsprechen der Datenbankprüfung', () {
    for (final slug in ['ab', 'mathe-lehrer', 'lernraum42', 'a1b2']) {
      expect(tutorPageSlugError(slug), isNull, reason: 'erlaubt: $slug');
    }
    for (final slug in [
      'a',
      '-abc',
      'abc-',
      'ABC',
      'a.b',
      'a_b',
      'www',
      'admin',
      'klassen',
      'a' * 64,
    ]) {
      expect(tutorPageSlugError(slug), isNotNull, reason: 'abgelehnt: $slug');
    }
  });

  test('Tutor-Seiten: Host wird nur auf den eigenen Namensraum abgebildet', () {
    expect(
      tutorPageSlugFromHost('mathe-lehrer.pages.finders.page'),
      'mathe-lehrer',
    );
    expect(
      tutorPageSlugFromHost('Mathe-Lehrer.pages.finders.page:443'),
      'mathe-lehrer',
    );
    expect(tutorPageSlugFromHost('pages.finders.page'), isNull);
    expect(tutorPageSlugFromHost('www.pages.finders.page'), isNull);
    expect(tutorPageSlugFromHost('a.b.pages.finders.page'), isNull);
    expect(tutorPageSlugFromHost('beeps.finders.page'), isNull);
    expect(tutorPageSlugFromHost('mathe.pages.finders.page.evil.test'), isNull);
    expect(tutorPageSlugFromHost('x.klassen.benconnect.cyou'), isNull);
  });

  test('Tutor-Seiten: Adresse wird aus dem Slug gebildet', () {
    expect(tutorPageUrl('mathe'), 'https://mathe.pages.finders.page');
  });

  test('Tutor-Seiten: Sicherheitsheader verbieten Skripte', () {
    final csp = tutorPageSecurityHeaders['Content-Security-Policy']!;
    expect(csp, contains("default-src 'none'"));
    expect(csp, isNot(contains('script-src')));
    expect(csp, isNot(contains("'unsafe-eval'")));
    expect(csp, contains("frame-ancestors 'none'"));
    expect(tutorPageSecurityHeaders['X-Frame-Options'], 'DENY');
  });
}
