import 'package:test/test.dart';

import '../lib/classrooms.dart';

void expectValue(bool condition, String caseName) {
  if (!condition) throw StateError('Failed: $caseName');
}

void main() {
  test('classroom slug, host and return-path rules', () {
    expectValue(classroomSlugError('10d') == null, 'numeric class slug');
    expectValue(classroomSlugError('9d') == null, 'two-character class slug');
    expectValue(classroomSlugError('8a') == null, 'two-character example slug');
    expectValue(classroomSlugError('informatik') == null, 'named class slug');
    expectValue(classroomSlugError('a-b') == null, 'hyphenated class slug');
    for (final slug in [
      'a',
      '-abc',
      'abc-',
      'ABC',
      'a.b',
      'admin',
      'api',
      'a' * 64,
    ]) {
      expectValue(classroomSlugError(slug) != null, 'reject slug $slug');
    }
    expectValue(
      classroomSlugFromHost('10d.klassen.benconnect.cyou') == '10d',
      'class host',
    );
    expectValue(
      classroomSlugFromHost('9d.klassen.benconnect.cyou') == '9d',
      'two-character class host',
    );
    for (final host in [
      'beeps.finders.page',
      '10d.klassen.benconnect.cyou.evil.test',
      'foo.10d.klassen.benconnect.cyou',
      'admin.klassen.benconnect.cyou',
      '10d.KLASSEN.benconnect.cyou',
    ]) {
      expectValue(classroomSlugFromHost(host) == null, 'reject host $host');
    }
    expectValue(
      safeClassroomPath('/hausaufgaben/abc') == '/hausaufgaben/abc',
      'classroom return path',
    );
    for (final path in [
      '//evil.test',
      'https://evil.test',
      '/\\evil',
      '/admin',
      '/hausaufgaben/abc#fragment',
    ]) {
      expectValue(safeClassroomPath(path) == null, 'reject return path $path');
    }
  });
}
