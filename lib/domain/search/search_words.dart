/// Turning text into words that can be compared, in English and Hindi
/// letters.
library;

/// Words for the same thing, so each finds the others. Add a line for more.
final List<Set<String>> _sameMeaning = [
  'water pani paani पानी',
  'village villages gaon gaav gav गाँव',
  'health healthy swasth swasthya swasthy sehat स्वस्थ स्वास्थ्य सेहत',
  'farmer farmers farming kisan kheti किसान',
  'song songs geet गीत',
  'sleep neend नींद',
  'exam exams pariksha परीक्षा',
  'calm peace shanti शांति',
].map((line) => wordsOf(line).toSet()).toList();

/// Too common to search for, unless they are all there is.
const _common = {
  'the', 'a', 'of', 'in', 'on', 'ki', 'ka', 'ke', 'se', 'and', //
};

final _word = RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true);

/// Letters with a dot below, as one character, and the plain letter.
const _dotted = {
  0x0929: 0x0928, 0x0931: 0x0930, 0x0934: 0x0933, 0x0958: 0x0915, //
  0x0959: 0x0916, 0x095A: 0x0917, 0x095B: 0x091C, 0x095C: 0x0921,
  0x095D: 0x0922, 0x095E: 0x092B, 0x095F: 0x092F,
};

/// [text] without capitals, apostrophes or accents, and with the Hindi
/// spellings that people mix written one way.
String plain(String text) {
  final result = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    switch (rune) {
      // Accents, the Hindi dot below, and apostrophes.
      case >= 0x0300 && <= 0x036F || 0x093C || 0x27 || 0x2019:
        break;
      // Chandrabindu, often typed as anusvara.
      case 0x0901:
        result.writeCharCode(0x0902);
      default:
        result.writeCharCode(_dotted[rune] ?? rune);
    }
  }
  return result.toString();
}

/// The words of [text], as [plain] writes them.
List<String> wordsOf(String text) => [
  for (final match in _word.allMatches(plain(text))) match[0]!,
];

/// The words to look for in what a listener typed.
List<String> searchWordsOf(String query) {
  final words = wordsOf(query);
  final rare = [
    for (final word in words)
      if (!_common.contains(word)) word,
  ];
  return rare.isEmpty ? words : rare;
}

/// How well [word] answers [asked], from 0 (not at all) to 1 (the same).
/// Both must be [plain]. [close] also accepts small spelling mistakes.
double matchOf(String asked, String word, {bool close = false}) {
  if (word == asked) return 1;
  if (word.startsWith(asked)) return 0.9;
  for (final group in _sameMeaning) {
    if (group.contains(asked) &&
        group.any((w) => w == word || w.length > 3 && word.contains(w))) {
      return 0.8;
    }
  }
  if (asked.length > 3 && word.contains(asked)) return 0.6;
  if (!close || asked.length <= 4) return 0;
  final allowed = asked.length < 8 ? 1 : 2;
  final start = word.length > asked.length
      ? word.substring(0, asked.length)
      : word;
  return _isWithin(asked, word, allowed) || _isWithin(asked, start, allowed)
      ? 0.35
      : 0;
}

/// Whether [a] becomes [b] with at most [allowed] letters added, removed or
/// changed.
bool _isWithin(String a, String b, int allowed) {
  if ((a.length - b.length).abs() > allowed) return false;
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      final changed = row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
      final added = next[j - 1] + 1;
      final removed = row[j] + 1;
      next.add([changed, added, removed].reduce((x, y) => x < y ? x : y));
    }
    row = next;
  }
  return row.last <= allowed;
}
