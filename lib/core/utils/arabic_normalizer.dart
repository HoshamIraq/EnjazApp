/// تطبيع النص العربي لأغراض البحث وتوحيد المفاتيح دون تغيير النص الأصلي المخزن.
abstract final class ArabicNormalizer {
  static final RegExp _diacritics = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );
  static final RegExp _multiSpace = RegExp(r'\s+');

  static String normalize(String input) {
    final trimmed = input.trim().replaceAll(_multiSpace, ' ');
    if (trimmed.isEmpty) return '';

    final stripped = trimmed.replaceAll(_diacritics, '');
    final buffer = StringBuffer();
    for (final rune in stripped.runes) {
      switch (rune) {
        case 0x0622: // آ
        case 0x0623: // أ
        case 0x0625: // إ
        case 0x0671: // ٱ
          buffer.write('ا');
        case 0x0649: // ى
          buffer.write('ي');
        case 0x0629: // ة
          buffer.write('ه');
        default:
          buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().toLowerCase();
  }
}
