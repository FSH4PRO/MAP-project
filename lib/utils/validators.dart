import 'arabic_text.dart';

String? required(String? value, [String message = 'هذا الحقل مطلوب']) {
  if (value == null || value.trim().isEmpty) {
    return message;
  }
  return null;
}

String? minLength(String? value, int min, [String? label]) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  if (text.length < min) {
    final name = label ?? 'القيمة';
    return '$name يجب أن يكون طوله على الأقل $min أحرف';
  }
  return null;
}

String? maxLength(String? value, int max, [String? label]) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  if (text.length > max) {
    final name = label ?? 'القيمة';
    return '$name يجب أن يكون طوله أقل من أو يساوي $max حرفاً';
  }
  return null;
}

String? email(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
    return 'البريد الإلكتروني غير صالح';
  }
  return null;
}

String? phone(String? value) {
  final text = normalizeDigits(value?.trim() ?? '');
  if (text.isEmpty) return null;

  if (!RegExp(r'^\+?[0-9 ]+$').hasMatch(text)) {
    return 'رقم الهاتف يحتوي أحرفاً غير مسموح بها';
  }

  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length < 7 || digits.length > 15) {
    return 'رقم الهاتف يجب أن يحتوي بين 7 و15 رقمًا';
  }
  return null;
}

String? username(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'اسم المستخدم مطلوب';
  if (RegExp(r'\s').hasMatch(text)) {
    return 'اسم المستخدم يجب ألا يحتوي مسافات';
  }
  if (text.length < 3 || text.length > 30) {
    return 'اسم المستخدم من 3 إلى 30 حرفاً';
  }
  return null;
}

String? positiveInt(dynamic value, [String? label]) {
  final name = label ?? 'القيمة';
  if (value == null) {
    return '$name مطلوبة';
  }

  final parsed = value is int
      ? value
      : int.tryParse(normalizeDigits(value.toString().trim()));
  if (parsed == null || parsed < 1) {
    return '$name يجب أن تكون قيمة صحيحة أكبر من صفر';
  }
  return null;
}

/// Required, 1 to [maxCreditHours].
String? creditHours(dynamic value) {
  final error = positiveInt(value, 'ساعات المادة');
  if (error != null) return error;
  final hours = value is int
      ? value
      : int.parse(normalizeDigits(value.toString().trim()));
  return hours > maxCreditHours
      ? 'ساعات المادة يجب ألا تتجاوز $maxCreditHours'
      : null;
}

const int maxCreditHours = 12;

String? yearRange(String? value) {
  final text = normalizeDigits(value?.trim() ?? '');
  if (text.isEmpty) return null;
  if (!RegExp(r'^\d{4}$').hasMatch(text)) {
    return 'السنة غير صالحة';
  }
  final year = int.tryParse(text);
  if (year == null || year < 1900 || year > 2100) {
    return 'السنة غير صالحة';
  }
  return null;
}

String? studentNumber(String? value) {
  final text = normalizeDigits(value?.trim() ?? '');
  if (text.isEmpty) return 'رقم الطالب مطلوب';
  if (text.length > 30) {
    return 'رقم الطالب يجب ألا يتجاوز 30 حرفاً';
  }
  if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(text)) {
    return 'رقم الطالب يسمح بأحرف وأرقام فقط';
  }
  return null;
}

String? subjectCode(String? value) {
  final text = normalizeDigits(value?.trim() ?? '');
  if (text.isEmpty) return 'رمز المادة مطلوب';
  if (text.length > 30) {
    return 'رمز المادة يجب ألا يتجاوز 30 حرفاً';
  }
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(text)) {
    return 'رمز المادة يسمح بأحرف وأرقام وـ فقط';
  }
  return null;
}

/// Academic semesters offered by the app (FR14).
const List<String> semesterOptions = ['الأول', 'الثاني', 'الصيفي'];

String? semester(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'الفصل الدراسي مطلوب';
  if (!semesterOptions.contains(text)) {
    return 'اختر الفصل الدراسي من القائمة';
  }
  return null;
}

/// Academic year such as `2025-2026` (two consecutive years).
String? academicYear(String? value) {
  final text = normalizeDigits(value?.trim() ?? '');
  if (text.isEmpty) return 'العام الأكاديمي مطلوب';
  final match = RegExp(r'^(\d{4})-(\d{4})$').firstMatch(text);
  if (match == null) return 'اكتب العام الأكاديمي بالصيغة 2025-2026';
  final start = int.parse(match.group(1)!);
  final end = int.parse(match.group(2)!);
  if (end != start + 1) {
    return 'العام الأكاديمي يجب أن يكون سنتين متتاليتين مثل 2025-2026';
  }
  if (start < 2025 || start > 2100) {
    return 'العام الأكاديمي يجب أن يكون 2025-2026 أو أحدث';
  }
  return null;
}

String? blankToNull(String? value) {
  final text = value?.trim() ?? '';
  return text.isEmpty ? null : text;
}
