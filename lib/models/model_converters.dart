/// Type-safe conversions between SQLite rows, domain IDs, and UTC timestamps.
abstract final class ModelConverters {
  static String id(Map<String, Object?> row) => _integer(row, 'id').toString();

  static String requiredString(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is String) return value;
    throw FormatException('Expected text in database column "$key".');
  }

  static String? optionalString(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null || value is String) return value as String?;
    throw FormatException('Expected nullable text in database column "$key".');
  }

  static int requiredInt(Map<String, Object?> row, String key) =>
      _integer(row, key);

  static String? optionalId(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null) return null;
    if (value is int) return value.toString();
    throw FormatException('Expected nullable integer ID in column "$key".');
  }

  static double requiredDouble(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is num) return value.toDouble();
    throw FormatException('Expected numeric value in database column "$key".');
  }

  static double? optionalDouble(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null) return null;
    if (value is num) return value.toDouble();
    throw FormatException(
      'Expected nullable number in database column "$key".',
    );
  }

  static DateTime requiredDateTime(Map<String, Object?> row, String key) =>
      DateTime.parse(requiredString(row, key)).toUtc();

  static DateTime? optionalDateTime(Map<String, Object?> row, String key) {
    final value = optionalString(row, key);
    return value == null ? null : DateTime.parse(value).toUtc();
  }

  static int databaseId(String id) {
    final value = databaseIdOrNull(id);
    if (value == null) {
      throw FormatException('Expected a positive integer database ID.');
    }
    return value;
  }

  static int? databaseIdOrNull(String id) {
    final value = int.tryParse(id);
    return value != null && value > 0 ? value : null;
  }

  static String? dateTimeJson(DateTime? value) =>
      value?.toUtc().toIso8601String();

  static String dateTimeValue(DateTime value) =>
      value.toUtc().toIso8601String();

  static int _integer(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is int) return value;
    throw FormatException('Expected integer in database column "$key".');
  }
}
