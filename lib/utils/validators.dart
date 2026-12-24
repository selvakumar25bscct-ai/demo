/// Pure, reusable validation helpers with zero UI or storage dependencies.
abstract final class Validators {
  static bool isNotBlank(String? value) =>
      value != null && value.trim().isNotEmpty;

  static bool isValidEmail(String? value) {
    if (!isNotBlank(value)) return false;
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value!.trim());
  }

  static bool isValidPhoneNumber(String? value) {
    if (!isNotBlank(value)) return false;
    final trimmed = value!.trim();
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    return RegExp(r'^\+?[0-9()\s.-]+$').hasMatch(trimmed) &&
        digits.length >= 7 &&
        digits.length <= 15;
  }

  static bool isValidPassword(String? value) =>
      value != null && value.length >= 8;
}
