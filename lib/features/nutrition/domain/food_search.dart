/// Food search that understands Kerala spelling variants (parotta/porotta,
/// puttu/pittu, idiyappam/noolappam…) and ranks better sources first. Pure.
library;

/// Spelling variants → one canonical form. Keys and values are already
/// "collapsed" (lower-case, doubled letters reduced to one), so parotta,
/// porotta and barotta all meet at "parota".
const _variants = {
  'porota': 'parota',
  'barota': 'parota',
  'pitu': 'putu',
  'idiapam': 'idiyapam',
  'nolapam': 'idiyapam',
  'idly': 'idli',
  'dosai': 'dosa',
  'thosai': 'dosa',
  'sambhar': 'sambar',
  'aviyal': 'avial',
  'biriyani': 'biryani',
  'chapathi': 'chapati',
  'daal': 'dal',
  'dhal': 'dal',
  'parupu': 'dal',
  'paripu': 'dal',
  'erisery': 'erisery',
  'eriseri': 'erisery',
  'erisheri': 'erisery',
  'payasa': 'payasam',
  'puri': 'pori',
  'cassava': 'kapa',
  'tapioca': 'kapa',
  'maracheni': 'kapa',
  'omelet': 'omelete',
};

/// Lower-case words with punctuation removed, doubled letters collapsed and
/// spelling variants mapped to one form.
List<String> canonicalWords(String text) {
  final words = text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .split(' ')
      .where((w) => w.isNotEmpty);
  return [
    for (final w in words)
      () {
        final collapsed = w.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
        return _variants[collapsed] ?? collapsed;
      }(),
  ];
}

String canonical(String text) => canonicalWords(text).join(' ');

/// How trustworthy a food's numbers are — higher wins in search and in
/// de-duplication. Your own foods/edits > built-in > IFCT > INDB > estimate.
enum FoodRank { estimate, indb2025, ifct2017, builtIn, yours }

FoodRank rankOf({required bool isCustom, String? source}) {
  if (isCustom || (source?.startsWith('override:') ?? false)) {
    return FoodRank.yours;
  }
  return switch (source) {
    null => FoodRank.builtIn,
    'ifct2017' => FoodRank.ifct2017,
    'indb2025' => FoodRank.indb2025,
    _ => FoodRank.estimate,
  };
}

/// Something searchable: a name, extra names, and its rank.
class SearchableFood<T> {
  const SearchableFood(this.value, this.name, this.aliases, this.rank);
  final T value;
  final String name;
  final List<String> aliases;
  final FoodRank rank;
}

/// Foods matching [query], best first. Every query word must start a word in
/// the name or an alias (in canonical spelling). Order: name match before
/// alias match; then source (yours > built-in > IFCT > INDB > estimate, so
/// estimates always come after real data); then exact name or alias, typed spelling,
/// names starting with the query, shorter names.
List<T> searchFoods<T>(String query, List<SearchableFood<T>> foods) {
  final q = canonicalWords(query);
  if (q.isEmpty) {
    final all = [...foods]
      ..sort((a, b) {
        final r = b.rank.index.compareTo(a.rank.index);
        return r != 0
            ? r
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return [for (final f in all) f.value];
  }
  bool matches(List<String> words) =>
      q.every((qw) => words.any((w) => w.startsWith(qw)));

  final scored = <(SearchableFood<T>, int)>[];
  for (final f in foods) {
    final name = canonicalWords(f.name);
    int score;
    if (name.join(' ') == q.join(' ')) {
      score = 3;
    } else if (matches(name)) {
      // An alias spelled exactly as typed counts as an exact name
      // ("parotta" → Kerala Parotta, a.k.a. Porotta, before Kothu parotta).
      score = f.aliases.any((a) => canonical(a) == q.join(' ')) ? 3 : 2;
    } else if (f.aliases.any((a) => matches(canonicalWords(a)))) {
      score = 1;
    } else {
      continue;
    }
    scored.add((f, score));
  }
  // Typing a name exactly as it's spelled beats a match via a variant
  // ("kappa" → Kappa before Tapioca, which only matches as a variant).
  final literal = query.trim().toLowerCase();
  int spelled(SearchableFood<T> f) =>
      f.name.toLowerCase().contains(literal) ? 1 : 0;
  int starts(SearchableFood<T> f) =>
      canonical(f.name).startsWith(q.first) ? 1 : 0;
  scored.sort((a, b) {
    // Name match beats alias match…
    final nameA = a.$2 >= 2 ? 1 : 0, nameB = b.$2 >= 2 ? 1 : 0;
    if (nameA != nameB) return nameB.compareTo(nameA);
    // …then source: yours > built-in > IFCT > INDB > estimate…
    final r = b.$1.rank.index.compareTo(a.$1.rank.index);
    if (r != 0) return r;
    // …then exact name, typed spelling, starts-with, shorter name.
    final s = b.$2.compareTo(a.$2);
    if (s != 0) return s;
    final l = spelled(b.$1).compareTo(spelled(a.$1));
    if (l != 0) return l;
    final st = starts(b.$1).compareTo(starts(a.$1));
    if (st != 0) return st;
    return a.$1.name.length.compareTo(b.$1.name.length);
  });
  return [for (final (f, _) in scored) f.value];
}
