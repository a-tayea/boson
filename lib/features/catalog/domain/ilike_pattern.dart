/// Escapes a product-name fragment for `ILIKE`.
///
/// PostgreSQL treats `\`, `%`, and `_` as pattern syntax. The backslash is
/// escaped first so a later percent or underscore escape is not itself
/// escaped a second time. The caller adds the surrounding `%` wildcards.
String escapeIlike(String text) {
  return text
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}
