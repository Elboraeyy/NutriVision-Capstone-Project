/// A person's name for display: trimmed, with the first letter of every word
/// in capitals ("ahmed khaled" → "Ahmed Khaled"). Only the display changes;
/// the stored name stays as the user typed it (owner request, 2026-12-03).
String displayName(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .map((word) => word[0].toUpperCase() + word.substring(1))
    .join(' ');
