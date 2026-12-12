/// Represents the 32-bit Data Classification Vector for Threat Modeling.
/// Encapsulates sensitivity, integrity, impact, origin (provenance),
/// caveats, dissemination (TLP), and temporal decay (TTL) into a single integer.
class DataClassification {
  /// The raw 32-bit integer vector.
  final int value;

  const DataClassification([this.value = 0]);

  // --- Bitmasks ---
  static const int _sensitivityMask = 0x7; // Bits 0-2
  static const int _integrityMask = 0x18; // Bits 3-4 (0x3 << 3)
  static const int _impactMask = 0x60; // Bits 5-6 (0x3 << 5)
  static const int _originMask = 0x380; // Bits 7-9 (0x7 << 7)
  static const int _caveatsMask = 0x3FC00; // Bits 10-17 (0xFF << 10)
  static const int _tlpMask = 0x1C0000; // Bits 18-20 (0x7 << 18)
  static const int _ttlMask = 0xE00000; // Bits 21-23 (0x7 << 21)

  // --- Dimensions ---

  /// Sensitivity / Classification (Bits 0–2)
  /// 0: UNCLASSIFIED, 1: INTERNAL, 2: CONFIDENTIAL, 3: RESTRICTED, 4: COMPARTMENTED, 5: TOP_SECRET
  int get sensitivity => value & 0x7;

  /// Integrity & Assurance (Bits 3–4)
  /// 0: UNVERIFIED, 1: TRANSPORT_VERIFIED, 2: SIGNED_IMMUTABLE, 3: HARDWARE_SEALED
  int get integrity => (value >> 3) & 0x3;

  /// Impact (Availability) (Bits 5–6)
  /// 0: NONE, 1: LOW, 2: MODERATE, 3: HIGH
  int get impact => (value >> 5) & 0x3;

  /// Origin / Provenance (Bits 7–9)
  /// 0: UNTRUSTED_EXTERNAL, 1: THIRD_PARTY_EXTERNAL, 2: INTERNAL_USER,
  /// 3: INTERNAL_SERVICE, 4: CONTROL_PLANE, 5: HARDWARE_ATTESTED
  int get origin => (value >> 7) & 0x7;

  /// Regulatory & Special Handling Caveats (Bits 10–17), shifted down to 0–7.
  int get caveats => (value >> 10) & 0xFF;

  /// Dissemination Protocol (TLP) (Bits 18–20)
  /// 0: CLEAR, 1: GREEN, 2: AMBER, 3: AMBER_STRICT, 4: RED
  int get tlp => (value >> 18) & 0x7;

  /// Temporal Decay (TTL) (Bits 21–23)
  /// 0: EPHEMERAL, 1: SHORT_SESSION, 2: OPERATIONAL, 3: MEDIUM_TERM,
  /// 4: MULTI_YEAR, 5: PERPETUAL, 6: HISTORICAL, 7: UNKNOWN
  int get ttl => (value >> 21) & 0x7;

  // --- Caveat Constants (aligned to their bit positions in [value]) ---

  static const int caveatPii = 1 << 10;
  static const int caveatSpiPhi = 1 << 11;
  static const int caveatFinancialPci = 1 << 12;
  static const int caveatAuthSecret = 1 << 13;
  static const int caveatExportControl = 1 << 14;
  static const int caveatLegalHold = 1 << 15;
  static const int caveatSafetyCritical = 1 << 16;
  static const int caveatAuditEvidence = 1 << 17;

  // Legacy constant aliases for backwards compatibility.
  // ignore: constant_identifier_names
  static const int CAVEAT_PII = caveatPii;
  // ignore: constant_identifier_names
  static const int CAVEAT_SPI_PHI = caveatSpiPhi;
  // ignore: constant_identifier_names
  static const int CAVEAT_FINANCIAL_PCI = caveatFinancialPci;
  // ignore: constant_identifier_names
  static const int CAVEAT_AUTH_SECRET = caveatAuthSecret;
  // ignore: constant_identifier_names
  static const int CAVEAT_EXPORT_CONTROL = caveatExportControl;
  // ignore: constant_identifier_names
  static const int CAVEAT_LEGAL_HOLD = caveatLegalHold;
  // ignore: constant_identifier_names
  static const int CAVEAT_SAFETY_CRITICAL = caveatSafetyCritical;
  // ignore: constant_identifier_names
  static const int CAVEAT_AUDIT_EVIDENCE = caveatAuditEvidence;

  // --- Immutable Builders ---

  DataClassification copyWith({
    int? sensitivity,
    int? integrity,
    int? impact,
    int? origin,
    int? caveats,
    int? tlp,
    int? ttl,
  }) {
    var next = value;
    if (sensitivity != null) {
      next = (next & ~_sensitivityMask) | (sensitivity & 0x7);
    }
    if (integrity != null) {
      next = (next & ~_integrityMask) | ((integrity & 0x3) << 3);
    }
    if (impact != null) {
      next = (next & ~_impactMask) | ((impact & 0x3) << 5);
    }
    if (origin != null) {
      next = (next & ~_originMask) | ((origin & 0x7) << 7);
    }
    if (caveats != null) {
      next = (next & ~_caveatsMask) | ((caveats & 0xFF) << 10);
    }
    if (tlp != null) {
      next = (next & ~_tlpMask) | ((tlp & 0x7) << 18);
    }
    if (ttl != null) {
      next = (next & ~_ttlMask) | ((ttl & 0x7) << 21);
    }
    return DataClassification(next);
  }

  /// Returns a new classification with the given caveat bitmask added.
  DataClassification withCaveat(int caveatMask) {
    return DataClassification(value | (caveatMask & _caveatsMask));
  }

  /// Checks if a specific caveat bitmask (e.g. [caveatPii]) is set.
  bool hasCaveat(int caveatMask) => (value & caveatMask) != 0;

  /// Implements the High-Water-Mark (HWM) merge logic:
  /// - MAX() for Sensitivity, Impact, TLP, and TTL (active 0-5 dominates Historical 6)
  /// - MIN() for Origin and Integrity (lowest assurance dominates)
  /// - Bitwise OR for Caveats
  DataClassification merge(DataClassification other) {
    final s = sensitivity > other.sensitivity ? sensitivity : other.sensitivity;
    final i = integrity < other.integrity ? integrity : other.integrity;
    final im = impact > other.impact ? impact : other.impact;
    final o = origin < other.origin ? origin : other.origin;
    final c = caveats | other.caveats;
    final t = tlp > other.tlp ? tlp : other.tlp;

    int tt;
    if (ttl == 6 && other.ttl == 6) {
      tt = 6;
    } else if (ttl == 6) {
      tt = other.ttl;
    } else if (other.ttl == 6) {
      tt = ttl;
    } else {
      tt = ttl > other.ttl ? ttl : other.ttl;
    }

    final resultValue = (s & 0x7) |
        ((i & 0x3) << 3) |
        ((im & 0x3) << 5) |
        ((o & 0x7) << 7) |
        ((c & 0xFF) << 10) |
        ((t & 0x7) << 18) |
        ((tt & 0x7) << 21);

    return DataClassification(resultValue);
  }

  factory DataClassification.fromMap(dynamic map) {
    if (map == null) {
      return const DataClassification(0);
    }
    if (map is int) {
      return DataClassification(map);
    }
    if (map is List && map.isNotEmpty) {
      final first = map.first;
      if (first is num) {
        return DataClassification(first.toInt());
      }
      return const DataClassification(0);
    }
    if (map is Map) {
      final raw = map['value'];
      if (raw is num) {
        return DataClassification(raw.toInt());
      }
    }
    return const DataClassification(0);
  }

  Map<String, dynamic> toMap() => {'value': value};

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DataClassification &&
          runtimeType == other.runtimeType &&
          value == other.value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() =>
      'DataClassification(value: $value, sensitivity: $sensitivity, origin: $origin, '
      'integrity: $integrity, impact: $impact, '
      'caveats: 0x${caveats.toRadixString(16).toUpperCase()}, tlp: $tlp, ttl: $ttl)';
}
