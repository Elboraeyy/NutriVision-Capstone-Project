/// A person's name for display: trimmed, with the first letter of every word
/// in capitals ("ahmed khaled" → "Ahmed Khaled"). Only the display changes;
/// the stored name stays as the user typed it (owner request, 2026-12-03).
String displayName(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .map((word) => word[0].toUpperCase() + word.substring(1))
    .join(' ');

/// [text] trimmed with its first letter in capitals ("penne pasta" →
/// "Penne pasta"); the rest is unchanged. Used for food names, like recipe
/// ingredients (owner request, 2026-12-03).
String capitalizeFirst(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return trimmed;
  return trimmed[0].toUpperCase() + trimmed.substring(1);
}

/// The first word of [name] for display ("ahmed khalil" → "Ahmed"); Home
/// greets with it (owner request, 2026-12-04).
String firstName(String name) {
  final words = displayName(name).split(' ');
  return words.first;
}
