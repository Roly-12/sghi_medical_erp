/// Parse sécurisé des identifiants API (int, num, String).
int? parseId(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

int parseIdOrThrow(dynamic value) {
  final id = parseId(value);
  if (id == null) {
    throw ArgumentError('Identifiant invalide: $value');
  }
  return id;
}
