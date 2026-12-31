/// Utilities for parsing and formatting home care specialities consistently.
List<String> parseHomeCareSpecialities(dynamic rawSpecs) {
  if (rawSpecs == null) return const [];

  final separatorPattern = RegExp(
    r'ΓÇó|â€¢|\u2022|\u00B7|\u2219|\uFFFD|,|\r?\n',
  );

  final items = <String>[];
  void addCleanParts(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty || cleaned == 'null') return;
    for (final part in cleaned.split(separatorPattern)) {
      final t = part.trim();
      if (t.isNotEmpty && t != 'null') {
        items.add(t);
      }
    }
  }

  if (rawSpecs is List) {
    for (final e in rawSpecs) {
      final val =
          (e is Map ? (e['display_name'] ?? e['name']) : e)?.toString() ?? '';
      addCleanParts(val);
    }
  } else {
    addCleanParts(rawSpecs.toString());
  }
  return items;
}

/// Joins cleaned home care specialities with a dot separator (` • `).
String formatHomeCareSpecialities(dynamic rawSpecs) {
  return parseHomeCareSpecialities(rawSpecs).join(' • ');
}
