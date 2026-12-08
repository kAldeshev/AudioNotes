import 'package:audio_notes/features/tasks/presentation/providers/providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the quick widget buttons open their input', () {
    expect(
      WidgetLaunch.fromUri(
        Uri.parse('audionotes://add-task?source=widget&mode=line'),
      ),
      WidgetLaunch.oneLine,
    );
    expect(
      WidgetLaunch.fromUri(
        Uri.parse('audionotes://add-task?source=widget&mode=voice'),
      ),
      WidgetLaunch.voice,
    );
  });

  test('older widgets without a mode open voice', () {
    expect(
      WidgetLaunch.fromUri(Uri.parse('audionotes://add-task?source=widget')),
      WidgetLaunch.voice,
    );
    expect(WidgetLaunch.fromUri(null), WidgetLaunch.voice);
  });
}
