/// Licence plates. A plate is kept as typed in Latin letters and digits,
/// e.g. "ABJ 1234". A Saudi plate also has its Arabic side, worked out from
/// the Latin one: the 17 plate letters each have a fixed Arabic letter.
library;

/// Whether plates follow the Saudi format; set from the shop's country.
bool saudiPlates = true;

/// The Saudi plate letters, Latin to Arabic.
const saudiLetters = {
  'A': 'ا',
  'B': 'ب',
  'J': 'ح',
  'D': 'د',
  'R': 'ر',
  'S': 'س',
  'X': 'ص',
  'T': 'ط',
  'E': 'ع',
  'G': 'ق',
  'K': 'ك',
  'L': 'ل',
  'Z': 'م',
  'N': 'ن',
  'H': 'هـ',
  'U': 'و',
  'V': 'ى',
};

/// Arabic letters typed for a Saudi plate, to the Latin letter.
final _arabicToLatin = {
  for (final e in saudiLetters.entries) e.value: e.key,
  'ه': 'H',
  'ة': 'H',
  'ي': 'V',
  'أ': 'A',
  'إ': 'A',
  'آ': 'A',
};

const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

String _latinDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final a = _arabicDigits.indexOf(c);
    final p = _persianDigits.indexOf(c);
    b.write(a >= 0 ? '$a' : (p >= 0 ? '$p' : c));
  }
  return b.toString();
}

/// Arabic letters of a Saudi plate turned into the Latin ones; anything else is kept.
String _saudiLatin(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    if (c == 'ـ') continue; // tatweel, as in "هـ"
    b.write(_arabicToLatin[c] ?? c);
  }
  return b.toString();
}

final _saudiShape = RegExp(r'^([A-Z]{1,3})(\d{1,4})$');
final _saudiShapeReversed = RegExp(r'^(\d{1,4})([A-Z]{1,3})$');

/// The plate as stored: digits in Latin, letters in capitals, single spaces.
/// A Saudi plate becomes "ABJ 1234" however it was typed: Arabic or Latin
/// letters, digits first or last.
String cleanPlate(String input, {bool? saudi}) {
  var s = _latinDigits(input).toUpperCase().trim().replaceAll(RegExp(r'[\s\-_.]+'), ' ');
  if (saudi ?? saudiPlates) {
    final latin = _saudiLatin(s);
    final compact = latin.replaceAll(' ', '');
    final m = _saudiShape.firstMatch(compact) ?? _saudiShapeReversed.firstMatch(compact);
    if (m != null) {
      final letters = m.group(1)!.contains(RegExp(r'\d')) ? m.group(2)! : m.group(1)!;
      final digits = m.group(1)!.contains(RegExp(r'\d')) ? m.group(1)! : m.group(2)!;
      if (letters.split('').every(saudiLetters.containsKey)) return '$letters $digits';
    }
  }
  return s;
}

/// A search key for a plate: the cleaned plate without spaces.
String plateKey(String input, {bool? saudi}) => cleanPlate(input, saudi: saudi).replaceAll(' ', '');

/// The two sides of a Saudi plate, or null when [plate] is not one.
/// Returns (Latin letters, digits, Arabic letters, Arabic digits); the Arabic
/// letters are in reading order, written right to left.
(String, String, String, String)? saudiPlate(String plate) {
  final m = _saudiShape.firstMatch(plate.replaceAll(' ', ''));
  if (m == null) return null;
  final letters = m.group(1)!;
  if (!letters.split('').every(saudiLetters.containsKey)) return null;
  final digits = m.group(2)!;
  final arLetters = [for (final c in letters.split('')) saudiLetters[c]!].join(' ');
  final arDigits = [for (final c in digits.split('')) _arabicDigits[int.parse(c)]].join();
  return (letters.split('').join(' '), digits, arLetters, arDigits);
}

/// The plate as written in a sentence: a Saudi plate's Arabic side
/// ("ا ب ح ١٢٣٤") when [arabic], otherwise the plate as stored.
String plateText(String? plate, {bool arabic = false}) {
  final p = (plate ?? '').trim();
  if (p.isEmpty) return '';
  final sp = arabic ? saudiPlate(p) : null;
  if (sp == null) return p;
  return '${sp.$3} ${sp.$4}';
}
