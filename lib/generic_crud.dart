import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'crud.dart';

/// A reusable admin CRUD screen driven entirely by a field config list.
/// Point it at a Supabase table + a list of CrudFieldConfig and you get:
///   - a live list of rows (title = first field, subtitle = rest)
///   - an add button (FAB) that opens a form dialog
///   - tap a row to edit it
///   - swipe or long-press to delete
///
/// NOTE: this talks to Supabase.instance.client directly. If your
/// DatabaseLink class wraps the client differently, swap the two
/// `Supabase.instance.client` references below for e.g. DatabaseLink.client.
class GenericCrudPage extends StatefulWidget {
  final String title;
  final String tableName;
  final List<CrudFieldConfig> fields;
  final String orderByColumn;

  const GenericCrudPage({
    super.key,
    required this.title,
    required this.tableName,
    required this.fields,
    this.orderByColumn = 'created_at',
  });

  @override
  State<GenericCrudPage> createState() => _GenericCrudPageState();
}

class _GenericCrudPageState extends State<GenericCrudPage> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;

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
      final data = await _client
          .from(widget.tableName)
          .select()
          .order(widget.orderByColumn, ascending: false);
      setState(() {
        _rows = List<Map<String, dynamic>>.from(data as List);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this item?'),
        content: const Text('This can\'t be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _client.from(widget.tableName).delete().eq('id', row['id']);
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Deleted')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _CrudFormSheet(
        fields: widget.fields,
        existing: existing,
      ),
    );
    if (result == null) return;

    try {
      if (existing == null) {
        await _client.from(widget.tableName).insert(result);
      } else {
        await _client
            .from(widget.tableName)
            .update(result)
            .eq('id', existing['id']);
      }
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(existing == null ? 'Added' : 'Updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        title: Text(widget.title),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        child: const Icon(Icons.add),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _buildBody(scheme),
      ),
    );
  }

  Widget _buildBody(ColorScheme scheme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.error_outline, color: scheme.error, size: 40),
                const SizedBox(height: 12),
                Text(
                  'Couldn\'t load ${widget.title}.\n$_error',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          ),
        ],
      );
    }
    if (_rows.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 80),
            child: Center(
              child: Text(
                'No ${widget.title.toLowerCase()} yet.\nTap + to add one.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        ],
      );
    }

    final titleField = widget.fields.first;
    final subtitleFields = widget.fields.skip(1).where((f) => f.showInList);

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: _rows.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final row = _rows[index];
        final subtitle = subtitleFields
            .map((f) => '${f.label}: ${row[f.key] ?? '-'}')
            .join('  ·  ');
        return ListTile(
          title: Text('${row[titleField.key] ?? ''}'),
          subtitle: subtitle.isEmpty ? null : Text(subtitle),
          onTap: () => _openForm(existing: row),
          trailing: IconButton(
            icon: Icon(Icons.delete_outline, color: scheme.error),
            onPressed: () => _delete(row),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------
// Add / edit form, shown in a bottom sheet
// -----------------------------------------------------------------------
class _CrudFormSheet extends StatefulWidget {
  final List<CrudFieldConfig> fields;
  final Map<String, dynamic>? existing;

  const _CrudFormSheet({required this.fields, this.existing});

  @override
  State<_CrudFormSheet> createState() => _CrudFormSheetState();
}

class _CrudFormSheetState extends State<_CrudFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, dynamic> _values = {};
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      final initial = widget.existing?[field.key];
      if (field.type == CrudFieldType.boolean) {
        _values[field.key] = initial ?? false;
      } else {
        _controllers[field.key] =
            TextEditingController(text: initial?.toString() ?? '');
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final result = <String, dynamic>{};
    for (final field in widget.fields) {
      switch (field.type) {
        case CrudFieldType.boolean:
          result[field.key] = _values[field.key] ?? false;
          break;
        case CrudFieldType.number:
          result[field.key] =
              int.tryParse(_controllers[field.key]!.text.trim()) ?? 0;
          break;
        default:
          result[field.key] = _controllers[field.key]!.text.trim();
      }
    }
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isEditing ? 'Edit item' : 'Add item',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              for (final field in widget.fields) ...[
                _buildInput(field),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(isEditing ? 'Save changes' : 'Add'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInput(CrudFieldConfig field) {
    switch (field.type) {
      case CrudFieldType.boolean:
        return StatefulBuilder(
          builder: (context, setLocalState) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(field.label),
            value: _values[field.key] ?? false,
            onChanged: (v) => setLocalState(() => _values[field.key] = v),
          ),
        );
      case CrudFieldType.longText:
        return TextFormField(
          controller: _controllers[field.key],
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: field.label),
          validator: (v) => field.required && (v == null || v.trim().isEmpty)
              ? '${field.label} is required'
              : null,
        );
      case CrudFieldType.number:
        return TextFormField(
          controller: _controllers[field.key],
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: field.label),
          validator: (v) {
            if (field.required && (v == null || v.trim().isEmpty)) {
              return '${field.label} is required';
            }
            if (v != null && v.isNotEmpty && int.tryParse(v) == null) {
              return 'Enter a number';
            }
            return null;
          },
        );
      case CrudFieldType.date:
        return TextFormField(
          controller: _controllers[field.key],
          readOnly: true,
          decoration: InputDecoration(
            labelText: field.label,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          ),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime(2100),
            );
            if (picked != null) {
              _controllers[field.key]!.text =
                  picked.toIso8601String().split('T').first;
            }
          },
          validator: (v) => field.required && (v == null || v.trim().isEmpty)
              ? '${field.label} is required'
              : null,
        );
      case CrudFieldType.text:
        return TextFormField(
          controller: _controllers[field.key],
          decoration: InputDecoration(labelText: field.label),
          validator: (v) => field.required && (v == null || v.trim().isEmpty)
              ? '${field.label} is required'
              : null,
        );
    }
  }
}