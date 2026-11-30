/// VersiÃ³n de la app (mantener igual a `pubspec.yaml`). El servidor puede exigir una versiÃ³n mÃ­nima.
const kAppVersion = '1.2.10';

/// true si [current] es anterior a [minimum] (formato 1.2.3; vacÃ­o = sin mÃ­nimo).
bool isOlderVersion(String current, String minimum) {
  if (minimum.trim().isEmpty) return false;
  List<int> parts(String v) => v.split('.').map((p) => int.tryParse(p.replaceAll(RegExp(r'\D'), '')) ?? 0).toList();
  final a = parts(current);
  final b = parts(minimum);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x < y;
  }
  return false;
}
