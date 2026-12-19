/// CSV cells are quoted and spreadsheet formula prefixes neutralized.
String diagnosticCell(Object? value) {
  var s = value?.toString() ?? '';
  if (RegExp(r'^\s*[=+@-]').hasMatch(s)) s = "'$s";
  return '"${s.replaceAll('"', '""')}"';
}

String diagnosticCsv(List<Map<String, Object?>> rows) => [
  'created_at,payload',
  for (final row in rows)
    [diagnosticCell(row['created_at']), diagnosticCell(row['payload'])].join(','),
].join('\r\n');
