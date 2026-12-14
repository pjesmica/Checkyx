import 'package:checkyx/consts/demo_events.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('demo baze nemaju duplirana mesta ni barkodove', () {
    final prefixes = <String>{};
    for (final e in demoEvents) {
      expect(prefixes.add(e.codePrefix), isTrue, reason: e.name);
      expect(e.codePrefix.length, 8, reason: e.name);
      final seats = e.tickets
          .where((t) => t.tier.contains('sedište') || t.tier.contains('mesto'))
          .map((t) => t.tier)
          .toList();
      expect(seats.toSet().length, seats.length, reason: e.name);
      expect(e.tickets.where((t) => t.blockedReason != null).length,
          lessThanOrEqualTo(1));
      // ignore: avoid_print
      print('${e.name}: ${e.tickets.length} karata');
    }
  });
}
