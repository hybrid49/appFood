/// Nettoie et formate les titres de plats (souvent sales côté API).
class RecipeTitle {
  RecipeTitle._();

  static String display(String? raw) {
    if (raw == null) return 'Sans titre';
    var t = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) return 'Sans titre';

    // Enlève des suffixes marketing fréquents.
    t = t.replaceAll(
      RegExp(r'\s*[\|\-–—]\s*(easy|quick|best|healthy|recipe)\s*$', caseSensitive: false),
      '',
    );

    // Tout en majuscules → casse titre légère.
    if (t == t.toUpperCase() && t.length > 4) {
      t = _toTitleCase(t.toLowerCase());
    }

    return t;
  }

  static String _toTitleCase(String input) {
    return input.split(' ').map((w) {
      if (w.isEmpty) return w;
      if (w.length <= 2 && const {'a', 'an', 'of', 'or', 'to', 'in', 'on', 'au', 'de', 'la', 'le', 'et', 'du'}.contains(w)) {
        return w;
      }
      return '${w[0].toUpperCase()}${w.substring(1)}';
    }).join(' ');
  }
}
