// admin/services/report_export_service.dart
//
// Reusable exporter used by every report screen.
//
// Dependencies:
//   pdf: ">=3.11.1 <3.13.0"
//   printing: ^5.14.3
//   excel: ^4.0.6
//   csv: ^6.0.0
//   file_picker: ^12.3.0

import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart' as xls;
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ReportExportService {
  /// Builds a CSV and opens the native Save As dialog.
  ///
  /// Returns the saved file path/URI as a String,
  /// or null if the user cancels.
  static Future<String?> exportCsv({
    required String fileName,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) async {
    final csvData = const ListToCsvConverter().convert([
      headers,
      ...rows,
    ]);

    final bytes = Uint8List.fromList(
      csvData.codeUnits,
    );

    return _saveFile(
      fileName: '${_slugify(fileName)}.csv',
      bytes: bytes,
      dialogTitle: 'Save $fileName',
      allowedExtensions: ['csv'],
      mimeType: 'text/csv',
    );
  }

  /// Builds a single-sheet XLSX file and opens the native Save As dialog.
  ///
  /// Returns the saved file path/URI as a String,
  /// or null if the user cancels.
  static Future<String?> exportExcel({
    required String fileName,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) async {
    final workbook = xls.Excel.createExcel();
    final sheet = workbook['Report'];

    // Add column headers.
    sheet.appendRow(
      headers
          .map(
            (header) => xls.TextCellValue(header),
      )
          .toList(),
    );

    // Add data rows.
    for (final row in rows) {
      sheet.appendRow(
        row
            .map(
              (cell) => xls.TextCellValue(
            cell?.toString() ?? '',
          ),
        )
            .toList(),
      );
    }

    // Remove the default Sheet1.
    if (workbook.sheets.containsKey('Sheet1')) {
      workbook.delete('Sheet1');
    }

    final encodedBytes = workbook.encode();

    if (encodedBytes == null) {
      throw Exception('Failed to encode Excel file');
    }

    final bytes = Uint8List.fromList(
      encodedBytes,
    );

    return _saveFile(
      fileName: '${_slugify(fileName)}.xlsx',
      bytes: bytes,
      dialogTitle: 'Save $fileName',
      allowedExtensions: ['xlsx'],
      mimeType:
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  /// Builds a tabular PDF and opens the native Save As dialog.
  ///
  /// Returns the saved file path/URI as a String,
  /// or null if the user cancels.
  static Future<String?> exportPdf({
    required String title,
    required List<String> headers,
    required List<List<dynamic>> rows,
    String? subtitle,
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,

        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),

            if (subtitle != null)
              pw.Text(
                subtitle,
                style: const pw.TextStyle(
                  fontSize: 10,
                ),
              ),

            pw.SizedBox(height: 10),
          ],
        ),

        build: (context) => [
          pw.TableHelper.fromTextArray(
            headers: headers,

            data: rows
                .map(
                  (row) => row
                  .map(
                    (cell) => cell?.toString() ?? '',
              )
                  .toList(),
            )
                .toList(),

            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),

            cellStyle: const pw.TextStyle(
              fontSize: 8,
            ),

            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(
                0xFFEAF3FF,
              ),
            ),

            cellAlignment: pw.Alignment.centerLeft,
          ),
        ],
      ),
    );

    final pdfBytes = await doc.save();

    final bytes = Uint8List.fromList(
      pdfBytes,
    );

    return _saveFile(
      fileName: '${_slugify(title)}.pdf',
      bytes: bytes,
      dialogTitle: 'Save $title',
      allowedExtensions: ['pdf'],
      mimeType: 'application/pdf',
    );
  }

  /// Common file-saving method for CSV, Excel and PDF.
  ///
  /// file_picker 12.x uses:
  ///
  ///     FilePicker.saveFile(...)
  ///
  /// instead of:
  ///
  ///     FilePicker.platform.saveFile(...)
  ///
  /// The new API expects Uint8List and returns Uri?.
  static Future<String?> _saveFile({
    required String fileName,
    required Uint8List bytes,
    required String dialogTitle,
    required List<String> allowedExtensions,
    required String mimeType,
  }) async {
    final result = await FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );

    return result?.toString();
  }

  /// Converts a report title into a safe filename.
  ///
  /// Example:
  /// "User Travel Report" -> "user_travel_report"
  static String _slugify(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }
}