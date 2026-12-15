import 'package:como/alarms.dart';
import 'package:como/board_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseBoardKey reads the key from a link or a bare key', () {
    expect(parseBoardKey('https://x.github.io/khazna-accounts/#key=abc123def'), 'abc123def');
    expect(parseBoardKey('  abc123def456  '), 'abc123def456');
    expect(parseBoardKey('hello world'), isNull);
    expect(parseBoardKey(''), isNull);
  });

  test('alarm ids are stable, positive and differ per kind', () {
    const id = '6bf3b8fc-ba01-4c5d-a171-c0d28df5d941';
    final a = alarmId(id, AlarmKind.before);
    final b = alarmId(id, AlarmKind.atTime);
    expect(a, alarmId(id, AlarmKind.before));
    expect(a, isNot(b));
    expect(a, greaterThan(1)); // 1 is the test alarm
    expect(b, lessThan(1 << 31));
  });
}
