/// RFC 4180 text, with `;` accepted when the header uses it.
List<List<String>> parseCsv(String text) {
  if (text.startsWith('﻿')) text = text.substring(1);
  final firstLine = text.split('\n').first;
  final separator = firstLine.split(';').length > firstLine.split(',').length
      ? ';'
      : ',';
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  void endRow() {
    row.add('$cell');
    cell.clear();
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"' && cell.isEmpty) {
      quoted = true;
    } else if (c == separator) {
      row.add('$cell');
      cell.clear();
    } else if (c == '\n') {
      endRow();
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

String writeCsv(List<List<String>> rows) => [
  for (final row in rows)
    [
      for (final c in row)
        c.contains(RegExp(r'[",;\r\n]')) ? '"${c.replaceAll('"', '""')}"' : c,
    ].join(','),
].join('\r\n');
