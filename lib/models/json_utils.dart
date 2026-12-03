/// Kunci primer & kunci asing dari API berbentuk UUIDv7 (string), bukan angka.
String asId(dynamic v) => v == null ? '' : v.toString();

String? asIdOrNull(dynamic v) => v?.toString();

int asInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}

double asDouble(dynamic v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}
