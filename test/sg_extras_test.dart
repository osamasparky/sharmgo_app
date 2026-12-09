import 'package:flutter_test/flutter_test.dart';
import 'package:modeef/sg/widgets/sg_booking.dart';

void main() {
  final extras = <Map<String, dynamic>>[
    {'name': 'Lunch', 'price': 15, 'type': 'per_person'}, // legacy boat shape
    {'name': 'Dive', 'price': 40, 'type': 'one_time', 'per_person': 'on'},
    {'name': 'Photographer', 'price': 60, 'type': 'one_time'},
  ];

  test('per-person extras default to everyone and can be lowered', () {
    expect(SgExtras.estimate(extras, {0, 2}, people: 10), 15 * 10 + 60);
    expect(SgExtras.estimate(extras, {0, 1}, people: 10, counts: {0: 7, 1: 5}), 15 * 7 + 40 * 5);
    // A count above the group size is clamped.
    expect(SgExtras.estimate(extras, {1}, people: 3, counts: {1: 9}), 40 * 3);
  });

  test('payload sends number only for chosen per-person extras', () {
    final p = SgExtras.payload(extras, {1, 2}, people: 10, counts: {1: 5});
    expect(p[0]['enable'], 0);
    expect(p[0].containsKey('number'), isFalse);
    expect(p[1]['enable'], 1);
    expect(p[1]['number'], 5);
    expect(p[2]['enable'], 1);
    expect(p[2].containsKey('number'), isFalse);
  });
}
