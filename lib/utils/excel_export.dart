import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';

import 'file_download.dart';

/// One worksheet: a title row, a header row, then [rows]. Cells may be text,
/// numbers or null.
class ExcelSheetData {
  final String name;
  final String title;
  final List<String> headers;
  final List<double> widths;
  final List<List<Object?>> rows;

  /// Column whose equal neighbouring values are merged into one cell.
  final int? mergeColumn;

  /// Shown in bold below the rows.
  final List<Object?>? totalRow;

  const ExcelSheetData({
    required this.name,
    required this.title,
    required this.headers,
    required this.widths,
    required this.rows,
    this.mergeColumn,
    this.totalRow,
  });
}

// Excel has no built-in lakh/crore grouping (3,00,000)
const _rupees = r'[>=10000000]##\,##\,##\,##0;[>=100000]##\,##\,##0;##,##0';
const _rupeesPaise = r'[>=10000000]##\,##\,##\,##0.00;[>=100000]##\,##\,##0.00;##,##0.00';

Uint8List buildExcel(List<ExcelSheetData> sheets) {
  final excel = Excel.createExcel();
  excel.rename(excel.getDefaultSheet()!, sheets.first.name);

  final line = Border(borderStyle: BorderStyle.Thin);
  CellStyle style({bool bold = false, ExcelColor? background, ExcelColor? color, HorizontalAlign? align, NumFormat? format}) => CellStyle(
        bold: bold,
        backgroundColorHex: background ?? ExcelColor.none,
        fontColorHex: color ?? ExcelColor.black,
        horizontalAlign: align ?? HorizontalAlign.Left,
        verticalAlign: VerticalAlign.Center,
        textWrapping: TextWrapping.WrapText,
        leftBorder: line,
        rightBorder: line,
        topBorder: line,
        bottomBorder: line,
        numberFormat: format ?? NumFormat.standard_0,
      );

  for (final data in sheets) {
    final sheet = excel[data.name];
    final lastColumn = data.headers.length - 1;
    CellIndex at(int column, int row) => CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row);

    void write(int column, int row, Object? value, {bool bold = false, bool center = false, ExcelColor? background}) {
      final (cell, format) = switch (value) {
        null => (null, null),
        int v => (IntCellValue(v), null),
        double v => (DoubleCellValue(v), NumFormat.custom(formatCode: v == v.roundToDouble() ? _rupees : _rupeesPaise)),
        _ => (TextCellValue('$value'), null),
      };
      sheet.updateCell(
        at(column, row),
        cell,
        cellStyle: style(
          bold: bold,
          background: background,
          align: value is double ? HorizontalAlign.Right : (center || value is int ? HorizontalAlign.Center : null),
          format: format,
        ),
      );
    }

    final titleStyle = style(bold: true, background: ExcelColor.black, color: ExcelColor.white, align: HorizontalAlign.Center);
    sheet.merge(at(0, 0), at(lastColumn, 0), customValue: TextCellValue(data.title));
    sheet.setMergedCellStyle(at(0, 0), titleStyle);

    for (final (c, header) in data.headers.indexed) {
      write(c, 1, header, bold: true, center: true, background: ExcelColor.yellow);
      sheet.setColumnWidth(c, data.widths[c]);
    }

    const firstRow = 2;
    final merge = data.mergeColumn;
    for (final (r, row) in data.rows.indexed) {
      for (final (c, value) in row.indexed) {
        write(c, firstRow + r, value, bold: c == merge, center: c == merge, background: c == merge ? ExcelColor.grey200 : null);
      }
    }
    if (merge != null) {
      var start = 0;
      for (var r = 1; r <= data.rows.length; r++) {
        if (r < data.rows.length && data.rows[r][merge] == data.rows[start][merge]) continue;
        if (r - start > 1) sheet.merge(at(merge, firstRow + start), at(merge, firstRow + r - 1));
        start = r;
      }
    }

    final total = data.totalRow;
    if (total != null) {
      for (final (c, value) in total.indexed) {
        write(c, firstRow + data.rows.length, value, bold: true);
      }
    }
  }

  return _writeMergedCells(excel.encode()!);
}

/// The excel package leaves out the covered cells of a merged block. Excel
/// copes, but Mac and phone previews then shift the rest of the row, and the
/// block loses its outer border. Adds them back as empty, styled cells.
Uint8List _writeMergedCells(List<int> bytes) {
  final input = ZipDecoder().decodeBytes(bytes);
  final output = Archive();
  for (final file in input.files) {
    final content = file.content as List<int>;
    if (!file.name.startsWith('xl/worksheets/sheet')) {
      output.addFile(ArchiveFile(file.name, content.length, content));
      continue;
    }
    final patched = utf8.encode(_fillMergedCells(utf8.decode(content)));
    output.addFile(ArchiveFile(file.name, patched.length, patched));
  }
  return Uint8List.fromList(ZipEncoder().encode(output)!);
}

String _fillMergedCells(String xml) {
  // Sheets here have few columns, so references are always one letter + row
  final styles = {
    for (final m in RegExp(r'<c r="([A-Z]\d+)" s="(\d+)"').allMatches(xml)) m[1]!: m[2]!,
  };
  final missing = <int, Map<String, String>>{};
  for (final m in RegExp(r'<mergeCell ref="([A-Z])(\d+):([A-Z])(\d+)"').allMatches(xml)) {
    final style = styles['${m[1]}${m[2]}'];
    if (style == null) continue;
    for (var row = int.parse(m[2]!); row <= int.parse(m[4]!); row++) {
      for (var c = m[1]!.codeUnitAt(0); c <= m[3]!.codeUnitAt(0); c++) {
        final column = String.fromCharCode(c);
        if (styles.containsKey('$column$row')) continue;
        (missing[row] ??= {})[column] = '<c r="$column$row" s="$style"/>';
      }
    }
  }
  return xml.replaceAllMapped(RegExp(r'(<row r="(\d+)"[^>]*>)(.*?)</row>', dotAll: true), (row) {
    final extra = missing[int.parse(row[2]!)];
    if (extra == null) return row[0]!;
    final cells = {
      ...extra,
      for (final c in RegExp(r'<c r="([A-Z])\d+"[^>]*?(?:/>|>.*?</c>)', dotAll: true).allMatches(row[3]!)) c[1]!: c[0]!,
    };
    final columns = cells.keys.toList()..sort();
    return '${row[1]}${columns.map((c) => cells[c]).join()}</row>';
  });
}

/// Downloads [sheets] as `name dd-mm-yyyy.xlsx`.
void downloadExcel(String name, List<ExcelSheetData> sheets) {
  final d = DateTime.now();
  final date = '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
  downloadFile(
    buildExcel(sheets),
    '$name $date.xlsx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
}
