import 'package:json_annotation/json_annotation.dart';

part 'data_classification.g.dart';

/// Represents the 32-bit Data Classification Vector for Threat Modeling.
/// This class encapsulates sensitivity, provenance, integrity, impact, caveats, 
/// dissemination, and temporal decay into a single integer.
class DataClassification {
  /// The raw 32-bit integer vector.
  final int value;

  DataClassification([this.value = 0]);

  /// --- Dimensions ---

  /// Sensitivity / Classification (Bits 0–2)
  /// 0: UNCLASSIFIED, 1: INTERNAL, 2: CONFIDENTIAL, 3: RESTRICTED, 4: COMPARTMENTED, 5: TOP_SECRET
  int get sensitivity => value & 0x7;
  set sensitivity(int val) => value = (value & ~0x7) | (val & 0x7);

  /// Integrity & Assurance (Bits 3–4)
  /// 0: UNVERIFIED, 1: TRANSPORT_VERIFIED, 2: SIGNED_IMMUTABLE, 3: HARDWARE_SEALED
  int get integrity => (value >> 3) & 0x3;
  set integrity(int val) => value = (value & ~0x18) | ((val & 0x3) << 3);

  /// Impact (Availability) (Bits 5–6)
  /// 0: NONE, 1: LOW, 2: MODERATE, 3: HIGH
  int get impact => (value >> 5) & 0x3;
  set impact(int val) => value = (value & ~0x60) | ((val & 0x3) << 5);

  /// Origin / Provenance (Bits 7–9)
  /// 0: UNTRUSTED_EXTERNAL, 1: THIRD_PARTY_EXTERNAL, 2: INTERNAL_USER, 3: INTERNAL_SERVICE, 4: CONTROL_PLANE, 5: HARDWARE_ATTESTED
  int get origin => (value >> 7) & 0x7;
  set origin(int val) => value = (value & ~0xE0) | ((val & 0x7) << 7);

  /// Regulatory & Special Handling Caveats (Bits 10–17)
  /// Additive bitmask.
  int get caveats => (value >> 10) & 0xFF;
  set caveats(int val) => value = (value & ~0x3FC00) | ((val & 0xFF) << 10);

  /// Dissemination Protocol (TLP) (Bits 18–20)
  /// 0: CLEAR, 1: GREEN, 2: AMBER, 3: AMBER_STRICT, 4: RED
  int get tlp => (value >> 18) & 0x7;
  set tlp(int val) => value = (value & ~0x78000) | ((val & 0x7) << 18);

  /// Temporal Decay (TTL) (Bits 21–23)
  /// 0: EPHEMERAL, 1: SHORT_SESSION, 2: OPERATIONAL, 3: MEDIUM_TERM, 4: MULTI_YEAR, 5: PERPETUAL, 6: HISTORICAL, 7: UNKNOWN
  int get ttl => (value >> 21) & 0x7;
  set ttl(int val) => value = (value & ~0xFE0000) | ((val & 0x7) << 21);

  /// --- Caveat Constants ---

  static const int CAVEAT_PII = 1 << 10;
  static const int CAVEAT_SPI_PHI = 1 << 11;
  static const int CAVEAT_FINANCIAL_PCI = 1 << 12;
  static const int CAVEAT_AUTH_SECRET = 1 << 13;
  static const int CAVEAT_EXPORT_CONTROL = 1 << 14;
  static const int CAVEAT_LEGAL_HOLD = 1 << 15;
  static const int CAVEAT_SAFETY_CRITICAL = 1 << 16;
  static const int CAVEAT_AUDIT_EVIDENCE = 1 << 17;

  /// --- Helper Methods ---

  /// Checks if a specific caveat is set.
  bool hasCaveat(int caveatMask) => (caveats & caveatMask) != 0;

  /// Implements the High-Water-Mark (HWM) merge logic from the spec.
  /// Merges this vector with another using deterministic rules.
  DataClassification merge(DataClassification other) {
    int new_sensitivity = (sensitivity > other.sensitivity) ? sensitivity : other.sensitivity;
    if (new_sensitivity == 6) new_sensitivity = 0; // Correction: 6 is Historical, but HWM for live should prioritize higher. 
    // Actually spec says: MAX() for Sensitivity, Impact, TLP, and TTL.
    // MIN() for Origin and Integrity.
    // OR for Caveats.
    
    int new_sensitivity_hwm = (sensitivity > other.sensitivity) ? sensitivity : other.sensitivity;
    int new_origin_hwm = (origin < other.origin) ? origin : other.origin;
    int new_integrity_hwm = (integrity < other.integrity) ? integrity : other.integrity;
    int new_impact_hwm = (impact > other.impact) ? impact : other.impact;
    int new_caveats_hwm = caveats | other.caveats;
    int new_tlp_hwm = (tlp > other.tlp) ? tlp : other.tlp;
    int new_ttl_hwm = (ttl > other.ttl) ? ttl : other.ttl;
    // Handle Historical Degraded (6) logic: if one is perpetual(5) or multi-year(4) the other is forced to match unless one is historical(6).
    // Actually, spec says "highest risk or longest retention horizon dominates".
    // 5 (Perpetual) > 4 (Multi-Year) > 3 (Medium) > 2 (Op) > 1 (Short) > 0 (Ephemeral).
    // If one is 6 (Historical), it's lower priority than active 0-5.
    
    // Simplify: Max for the enums 0-5, and 7 for unknown.
    // Let's follow the spec's "MAX()" for Sensitivity, Impact, TLP, and TTL literally for now.
    
    int resultValue = 0;
    
    // Sensitivity
    int s = (sensitivity > other.sensitivity) ? sensitivity : other.sensitivity;
    resultValue |= (s & 0x7);
    
    // Origin
    int o = (origin < other.origin) ? origin : other.origin;
    resultValue |= (o << 7) & 0xE0;
    
    // Integrity
    int i = (integrity < other.integrity) ? integrity : other.integrity;
    resultValue |= (i << 3) & 0x18;
    
    // Impact
    int im = (impact > other.impact) ? impact : other.impact;
    resultValue |= (im << 5) & 0x60;
    
    // Caveats
    int c = caveats | other.caveats;
    resultValue |= (c << 10) & 0x3FC00;
    
    // TLP
    int t = (tlp > other.tlp) ? tlp : other.tlp;
    resultValue |= (t << 18) & 0x78000;
    
    // TTL
    int tt = (ttl > other.ttl) ? ttl : other.ttl;
    // Handling "Historical Degraded" (6) if it exists:
    if (ttl == 6 || other.ttl == 6) {
       // If one is historical but the other is active (0-5), the active one wins.
       if (ttl != 6 && other.ttl == 6) tt = ttl;
       else if (ttl == 6 && other.ttl != 6) tt = other.ttl;
       else tt = 6;
    }
    resultValue |= (tt << 21) & 0xFE0000;
  
    return DataClassification(resultValue);
  }
 
  factory DataClassification.fromMap(dynamic map) {
    if (map is List) {
      return DataClassification(map.first as int);
    }
    return DataClassification(map['value'] as int);
  }
 
  Map<String, dynamic> toMap() {
    return {'value': value};
  }
 
  @override
  String toString() => 'DataClassification(value: $value, sensitivity: $sensitivity, origin: $origin, integrity: $integrity, impact: $impact, caveats: 0x${caveats.toString(16).toUpperCase()}, tlp: $tlp, ttl: $ttl)';
}