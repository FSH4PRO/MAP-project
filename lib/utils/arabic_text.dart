String normalizeArabic(String input) {
  if (input.isEmpty) return '';

  var value = input
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll(RegExp(r'[\u064B-\u065F]'), '')
      .toLowerCase();

  return value.trim();
}

String normalizeDigits(String input) {
  const western = '0123456789';
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  const easternArabic = '۰۱۲۳۴۵۶۷۸۹';
  var value = input;
  for (var i = 0; i < western.length; i++) {
    value = value
        .replaceAll(arabicIndic[i], western[i])
        .replaceAll(easternArabic[i], western[i]);
  }
  return value;
}

String normalizeNumericInput(String input) => normalizeDigits(input);

String normalizeSearchText(String input) =>
    normalizeArabic(normalizeDigits(input));
