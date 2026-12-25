import 'dart:convert';

String _stamp(DateTime value) => value
    .toUtc()
    .toIso8601String()
    .replaceAll(RegExp(r'[-:]'), '')
    .replaceAll(RegExp(r'\.\d+Z$'), 'Z');

String _text(String value) => value
    .replaceAll(r'\', r'\\')
    .replaceAll(RegExp(r'\r\n|\r|\n'), r'\n')
    .replaceAll(',', r'\,')
    .replaceAll(';', r'\;');

String _fold(String line) {
  final result = StringBuffer();
  var bytes = 0;
  for (final rune in line.runes) {
    final symbol = String.fromCharCode(rune);
    final size = utf8.encode(symbol).length;
    if (bytes + size > 75) {
      result.write('\r\n ');
      bytes = 1;
    }
    result.write(symbol);
    bytes += size;
  }
  return result.toString();
}

String bookingCalendar(List<Map<String, dynamic>> events, bool en) {
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    en
        ? 'PRODID:-//BenConnect//Calendar//EN'
        : 'PRODID:-//BenConnect//Kalender//DE',
  ];
  for (final event in events) {
    lines.addAll([
      'BEGIN:VEVENT',
      'UID:${event['id']}@benconnect.cyou',
      'DTSTAMP:${_stamp(event['createdAt'] as DateTime)}',
      'DTSTART:${_stamp(event['start'] as DateTime)}',
      'DTEND:${_stamp(event['end'] as DateTime)}',
      'SUMMARY:${_text(event['roomName'] as String)}',
      'LOCATION:${_text(event['location'] as String)}',
      'END:VEVENT',
    ]);
  }
  lines.addAll(['END:VCALENDAR', '']);
  return lines.map(_fold).join('\r\n');
}
