import 'package:flutter_test/flutter_test.dart';
import 'package:yatrix/features/strava/services/step_counter.dart';

void main() {
  test('does not count steps from before the activity started', () {
    final b = StepBaseline();
    expect(b.add(48210), 0); // phone had walked 48k steps since boot
    expect(b.add(48250), 40);
    expect(b.add(48300), 90);
  });

  test('a sensor reset mid-activity keeps the steps already counted', () {
    final b = StepBaseline();
    b.add(1000);
    expect(b.add(1500), 500);
    expect(b.add(30), 530); // rebooted: 30 new steps
    expect(b.add(100), 600);
  });

  test('repeated identical readings do not add steps', () {
    final b = StepBaseline();
    b.add(10);
    expect(b.add(10), 0);
    expect(b.add(10), 0);
  });
}
