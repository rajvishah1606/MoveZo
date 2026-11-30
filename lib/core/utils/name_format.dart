/// Capitalises the first letter of every word in a person's name
/// ("ramesh kumar" → "Ramesh Kumar"). The rest of each word is left as the
/// API sent it, so names like "McDonald" or "DSouza" keep their casing. Extra
/// spaces collapse to one.
String capitalizeName(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .map((word) => word[0].toUpperCase() + word.substring(1))
    .join(' ');
