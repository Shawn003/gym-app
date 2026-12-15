/// Helpers for "100 g"-style servings, so food can be logged in grams (what
/// people actually weigh) instead of "number of servings". Pure.
library;

/// The base amount if [servingLabel] is a plain weight/volume like "100 g",
/// "250ml", "30 G" — else null (e.g. "1 piece", "1 plate").
({double amount, String unit})? measuredServing(String servingLabel) {
  final m = RegExp(
    r'^\s*(\d+(?:[.,]\d+)?)\s*(g|gm|gms|grams?|ml)\s*$',
    caseSensitive: false,
  ).firstMatch(servingLabel);
  if (m == null) return null;
  final amount = double.parse(m.group(1)!.replaceAll(',', '.'));
  if (amount <= 0) return null;
  final unit = m.group(2)!.toLowerCase() == 'ml' ? 'ml' : 'g';
  return (amount: amount, unit: unit);
}

/// Parses a number typed with either decimal separator ("1,5" or "1.5").
double? parseLocaleNumber(String text) {
  final t = text.trim().replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

/// A logged quantity that's almost certainly grams typed into a "servings"
/// box, e.g. 250 × "100 g" (= 25 kg). Returns the corrected quantity
/// (250 g → 2.5 servings), or null if it looks fine.
double? suspiciousQuantityFix(double quantity, String servingLabel) {
  final measured = measuredServing(servingLabel);
  if (measured == null) return null;
  // More than 20 servings of a 100 g food = over 2 kg in one sitting.
  if (quantity * measured.amount <= 2000) return null;
  return quantity / measured.amount;
}

/// A household serving, e.g. "1 appam" = 60 g.
typedef FoodServing = ({String label, double grams});

/// Typical serving sizes, matched against the food's name (first match
/// wins). Hand-set from common Kerala/Indian portions.
final List<(RegExp, List<FoodServing>)> _servingRules = [
  (
    RegExp(
      r'powder|garam masala|chaat masala|pickle|chutney|chammanthi|tadka|baghar|dressing|mayonnaise|tartare sauce|garlic sauce|toum',
    ),
    [(label: '1 tsp', grams: 5), (label: '1 tbsp', grams: 15)],
  ),
  // Eating out
  (RegExp(r'shawarma \(plate\)'), [(label: '1 plate', grams: 400)]),
  (RegExp(r'shawarma'), [(label: '1 roll', grams: 250)]),
  (RegExp(r'alfaham|al faham'),
      [(label: 'quarter', grams: 180), (label: 'half', grams: 360),
       (label: 'full', grams: 720)]),
  (RegExp(r'mandi'), [(label: '1 plate', grams: 600), (label: '1 cup rice', grams: 200)]),
  (RegExp(r'kuboos|khubz'), [(label: '1 kuboos', grams: 60)]),
  (RegExp(r'broasted|fried chicken'), [(label: '1 piece', grams: 120)]),
  (RegExp(r'kothu'), [(label: '1 plate', grams: 300)]),
  (RegExp(r'noodles|chowmein'), [(label: '1 plate', grams: 300)]),
  (RegExp(r'momo'), [(label: '1 momo', grams: 30)]),
  (RegExp(r'burger'), [(label: '1 burger', grams: 200)]),
  (RegExp(r'beef fry|ularthiyathu'), [(label: '1 cup', grams: 150)]),
  (RegExp(r'masala dosa'), [(label: '1 masala dosa', grams: 150)]),
  (RegExp(r'\bidli\b|\bidly\b'), [(label: '1 idli', grams: 35)]),
  (RegExp(r'\bdosa\b|uttapam'), [(label: '1 dosa', grams: 80)]),
  (RegExp(r'idiyappam|string hopper'), [(label: '1 piece', grams: 35)]),
  (RegExp(r'unniyappam'), [(label: '1 unniyappam', grams: 25)]),
  (RegExp(r'appam'), [(label: '1 appam', grams: 60)]),
  (RegExp(r'puttu'), [(label: '1 piece', grams: 100)]),
  (RegExp(r'parotta|porotta'), [(label: '1 parotta', grams: 90)]),
  (RegExp(r'chapati|\broti\b|phulka'), [(label: '1 chapati', grams: 40)]),
  (RegExp(r'bhatura'), [(label: '1 bhatura', grams: 70)]),
  (RegExp(r'\bpoori\b|\bpuri\b'), [(label: '1 poori', grams: 25)]),
  (RegExp(r'parantha|paratha'), [(label: '1 paratha', grams: 80)]),
  (RegExp(r'pazham pori|banana fritter'), [(label: '1 piece', grams: 70)]),
  (RegExp(r'banana chips'), [(label: '1 handful', grams: 30)]),
  (RegExp(r'\bvada\b|vadai'), [(label: '1 vada', grams: 40)]),
  (RegExp(r'pakoda|pakora'), [(label: '1 piece', grams: 20)]),
  (RegExp(r'bonda'), [(label: '1 bonda', grams: 50)]),
  (RegExp(r'cutlet'), [(label: '1 cutlet', grams: 50)]),
  (RegExp(r'kachori'), [(label: '1 kachori', grams: 50)]),
  (RegExp(r'gulab jamun'), [(label: '1 piece', grams: 40)]),
  (
    RegExp(r'biryani|pulao|pulav|fried rice'),
    [(label: '1 plate', grams: 300), (label: '1 cup', grams: 200)],
  ),
  (
    RegExp(r'boiled rice|steamed rice|plain rice|rice,? cooked|white rice'),
    [(label: '1 cup', grams: 160), (label: '1 plate', grams: 250)],
  ),
  (RegExp(r'payasam|kheer'), [(label: '1 cup', grams: 150)]),
  (RegExp(r'upma|poha|khichdi|kichdi|pongal'), [(label: '1 cup', grams: 200)]),
  (
    RegExp(
      r'sambar|rasam|\bdal\b|daal|curry|kootu|avial|olan|erissery|kaalan|stew|kurma|korma|sabzi|sabji|gravy|masala|chana|chole|rajma',
    ),
    [(label: '1 cup', grams: 200), (label: '1 small bowl', grams: 150)],
  ),
  (RegExp(r'thoran|poriyal|stir.?fry|upperi'), [(label: '1 cup', grams: 100)]),
  (RegExp(r'\btea\b|coffee|chai'), [(label: '1 cup', grams: 150)]),
  (
    RegExp(r'buttermilk|lassi|\bmoru\b|\bmilk\b'),
    [(label: '1 glass', grams: 200)],
  ),
  (RegExp(r'^egg|\begg,|boiled egg'), [(label: '1 egg', grams: 50)]),
  (RegExp(r'banana'), [(label: '1 banana', grams: 100)]),
  (RegExp(r'kappa|tapioca'), [(label: '1 cup', grams: 150)]),
];

/// Household servings for a food measured per gram/ml (e.g. "100 g"); empty
/// for foods already measured per piece/cup. Always log-able in grams too.
List<FoodServing> servingsFor(String name, String servingLabel) {
  if (measuredServing(servingLabel) == null) return const [];
  final n = name.toLowerCase();
  for (final (pattern, servings) in _servingRules) {
    if (pattern.hasMatch(n)) return servings;
  }
  return const [];
}

/// [count] × a [grams] serving, as a quantity of the food's own serving
/// (e.g. 2 appams of 60 g each, for a "100 g" food → 1.2).
double quantityForServing({
  required double grams,
  required double count,
  required String servingLabel,
}) {
  final m = measuredServing(servingLabel);
  return m == null ? count : count * grams / m.amount;
}
