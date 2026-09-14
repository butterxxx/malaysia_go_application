// admin/screens/report_detail_screen.dart

import 'package:flutter/material.dart';
import 'report_data_service.dart';
import 'report_export_service.dart';

class ReportDetailScreen extends StatefulWidget {
  final ReportType type;

  const ReportDetailScreen({super.key, required this.type});

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color greyText = Color(0xFF7A8499);
  static const Color deepBlue = Color(0xFF064A86);

  bool _loading = true;
  String? _error;
  ReportData? _report;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final report = await ReportDataService.fetch(widget.type);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load report: $e';
        _loading = false;
      });
    }
  }

  Future<void> _export(Future<String?> Function() action) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final savedPath = await action();
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(
              savedPath != null ? 'Saved to $savedPath' : 'Save cancelled',
            ),
          ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: Text(widget.type.title, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _buildError()
          : _buildContent(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: greyText)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final report = _report!;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSummaryRow(report.summary),
          const SizedBox(height: 16),
          _buildExportRow(report),
          const SizedBox(height: 16),
          _buildTable(report),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(Map<String, String> summary) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: summary.entries.map((entry) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE7EBF1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.value, style: const TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
              Text(entry.key, style: const TextStyle(color: greyText, fontSize: 10.5)),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildExportRow(ReportData report) {
    return Row(
      children: [
        Expanded(
          child: _exportButton(
            label: 'PDF',
            icon: Icons.picture_as_pdf_rounded,
            onTap: () => _export(() => ReportExportService.exportPdf(
              title: widget.type.title,
              subtitle: 'Generated ${DateTime.now().toString().split(' ').first}',
              headers: report.headers,
              rows: report.rows,
            )),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _exportButton(
            label: 'Excel',
            icon: Icons.grid_on_rounded,
            onTap: () => _export(() => ReportExportService.exportExcel(
              fileName: widget.type.title,
              headers: report.headers,
              rows: report.rows,
            )),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _exportButton(
            label: 'CSV',
            icon: Icons.table_rows_rounded,
            onTap: () => _export(() => ReportExportService.exportCsv(
              fileName: widget.type.title,
              headers: report.headers,
              rows: report.rows,
            )),
          ),
        ),
      ],
    );
  }

  Widget _exportButton({required String label, required IconData icon, required VoidCallback onTap}) {
    return OutlinedButton.icon(
      onPressed: _exporting ? null : onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: deepBlue,
        side: const BorderSide(color: Color(0xFFCFE4FF)),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }

  Widget _buildTable(ReportData report) {
    if (report.rows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('No data yet.', style: TextStyle(color: greyText))),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7EBF1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(const Color(0xFFF3F8FF)),
          columns: report.headers
              .map((h) => DataColumn(
            label: Text(h, style: const TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 12)),
          ))
              .toList(),
          rows: report.rows
              .map(
                (row) => DataRow(
              cells: row
                  .map((cell) => DataCell(
                Text(cell?.toString() ?? '', style: const TextStyle(fontSize: 12)),
              ))
                  .toList(),
            ),
          )
              .toList(),
        ),
      ),
    );
  }
}