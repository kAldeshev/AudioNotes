import 'package:audio_notes/core/recurrence/data/services/rrule_parser_impl.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an interval below one cannot repeat a day forever', () {
    for (final value in ['0', '-3', 'x']) {
      final rule = const RRuleParserImpl().parse('FREQ=DAILY;INTERVAL=$value');
      expect(rule!.interval, 1);
    }
    expect(
      const RRuleParserImpl().parse('FREQ=DAILY;INTERVAL=2')!.interval,
      2,
    );
  });
}
