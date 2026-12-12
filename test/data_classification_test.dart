import 'package:flutter_test/flutter_test.dart';
import 'package:sozu_tmt/models/data_classification.dart';

void main() {
  group('DataClassification bitfields', () {
    test('copyWith sets each dimension without corrupting neighbors', () {
      final dc = const DataClassification(0).copyWith(
        sensitivity: 5,
        integrity: 3,
        impact: 2,
        origin: 4,
        caveats: 0xA5,
        tlp: 4,
        ttl: 5,
      );

      expect(dc.sensitivity, 5);
      expect(dc.integrity, 3);
      expect(dc.impact, 2);
      expect(dc.origin, 4);
      expect(dc.caveats, 0xA5);
      expect(dc.tlp, 4);
      expect(dc.ttl, 5);
    });

    test('caveat helpers check aligned bit positions accurately', () {
      final dc = const DataClassification(0)
          .withCaveat(DataClassification.caveatPii)
          .withCaveat(DataClassification.caveatAuditEvidence);

      expect(dc.hasCaveat(DataClassification.caveatPii), isTrue);
      expect(dc.hasCaveat(DataClassification.caveatAuditEvidence), isTrue);
      expect(dc.hasCaveat(DataClassification.caveatFinancialPci), isFalse);
    });

    test('merge applies HWM rules (MAX sensitivity/impact/tlp/ttl, MIN origin/integrity, OR caveats)', () {
      final a = const DataClassification(0)
          .copyWith(sensitivity: 2, integrity: 3, impact: 1, origin: 4, tlp: 1, ttl: 2)
          .withCaveat(DataClassification.caveatPii);

      final b = const DataClassification(0)
          .copyWith(sensitivity: 4, integrity: 1, impact: 3, origin: 2, tlp: 3, ttl: 6)
          .withCaveat(DataClassification.caveatFinancialPci);

      final merged = a.merge(b);

      expect(merged.sensitivity, 4);
      expect(merged.integrity, 1);
      expect(merged.impact, 3);
      expect(merged.origin, 2);
      expect(merged.tlp, 3);
      expect(merged.ttl, 2); // Active TTL dominates Historical (6)
      expect(merged.hasCaveat(DataClassification.caveatPii), isTrue);
      expect(merged.hasCaveat(DataClassification.caveatFinancialPci), isTrue);
    });

    test('value equality and serialization work across List, Map, and int', () {
      const a = DataClassification(42);
      const b = DataClassification(42);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));

      expect(DataClassification.fromMap(a.toMap()), equals(a));
      expect(DataClassification.fromMap([42]), equals(a));
      expect(DataClassification.fromMap(42), equals(a));
      expect(DataClassification.fromMap(null), equals(const DataClassification(0)));
    });
  });
}
