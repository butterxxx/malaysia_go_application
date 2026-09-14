import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'crud.dart';

class GenericCrudPage extends StatefulWidget {
  final String title;
  final String tableName;
  final List<CrudFieldConfig> fields;

  /// Column used to sort the records.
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
  final SupabaseClient _client = Supabase.instance.client;

  List<Map<String, dynamic>> _rows = [];

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await _client
          .from(widget.tableName)
          .select()
          .order(widget.orderByColumn, ascending: false);

      if (!mounted) return;

      setState(() {
        _rows = List<Map<String, dynamic>>.from(data as List);
        _loading = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        '================================================',
      );
      debugPrint('CRUD LOAD ERROR');
      debugPrint('Table: ${widget.tableName}');
      debugPrint('Error: $e');
      debugPrint('Stack: $stackTrace');
      debugPrint(
        '================================================',
      );

      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = _friendlyError(e);
      });
    }
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _delete(Map<String, dynamic> row) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete item?',
            style: TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final id = row['id'];

    if (id == null) {
      _showMessage(
        'Unable to delete this item because its ID is missing.',
        isError: true,
      );
      return;
    }

    try {
      await _client
          .from(widget.tableName)
          .delete()
          .eq('id', id);

      await _load();

      if (!mounted) return;

      _showMessage('Deleted successfully.');
    } catch (e, stackTrace) {
      debugPrint('DELETE ERROR: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      _showMessage(
        'Delete failed: ${_friendlyError(e)}',
        isError: true,
      );
    }
  }

  // ============================================================
  // ADD / EDIT
  // ============================================================

  Future<void> _openForm({
    Map<String, dynamic>? existing,
  }) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _CrudFormSheet(
          title: widget.title,
          fields: widget.fields,
          existing: existing,
        );
      },
    );

    if (result == null) return;

    try {
      if (existing == null) {
        await _client
            .from(widget.tableName)
            .insert(result);
      } else {
        final id = existing['id'];

        if (id == null) {
          throw Exception(
            'The existing record does not contain an ID.',
          );
        }

        await _client
            .from(widget.tableName)
            .update(result)
            .eq('id', id);
      }

      await _load();

      if (!mounted) return;

      _showMessage(
        existing == null
            ? 'Added successfully.'
            : 'Updated successfully.',
      );
    } catch (e, stackTrace) {
      debugPrint(
        '================================================',
      );
      debugPrint('CRUD SAVE ERROR');
      debugPrint('Table: ${widget.tableName}');
      debugPrint('Error: $e');
      debugPrint('Stack: $stackTrace');
      debugPrint(
        '================================================',
      );

      if (!mounted) return;

      _showMessage(
        'Save failed: ${_friendlyError(e)}',
        isError: true,
      );
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    final scheme = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor:
          isError ? scheme.error : scheme.primary,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  // ============================================================
  // ERROR
  // ============================================================

  String _friendlyError(Object error) {
    final message = error.toString();

    if (message.contains('permission denied')) {
      return 'You do not have permission to perform this action.';
    }

    if (message.contains('row-level security')) {
      return 'Permission denied by Supabase Row Level Security.';
    }

    if (message.contains('duplicate key')) {
      return 'This value already exists.';
    }

    if (message.contains('violates not-null')) {
      return 'A required database field is missing.';
    }

    if (message.contains('violates foreign key')) {
      return 'This record is being used by another record.';
    }

    return message;
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,

      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading
            ? null
            : () => _openForm(),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      body: RefreshIndicator(
        onRefresh: _load,
        child: _buildBody(scheme),
      ),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody(ColorScheme scheme) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 100),
          Icon(
            Icons.error_outline_rounded,
            size: 52,
            color: scheme.error,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
            ),
            child: Text(
              'Unable to load ${widget.title}.\n\n$_error',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ),
        ],
      );
    }

    if (_rows.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.inbox_outlined,
            size: 58,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No ${widget.title.toLowerCase()} yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap Add to create a new item.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ],
      );
    }

    final titleField = widget.fields.first;

    final subtitleFields = widget.fields
        .skip(1)
        .where((field) => field.showInList)
        .toList();

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        16,
        12,
        16,
        100,
      ),
      itemCount: _rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final row = _rows[index];

        final title =
            row[titleField.key]?.toString().trim() ?? '';

        final subtitleParts = <String>[];

        for (final field in subtitleFields) {
          final value = row[field.key];

          if (value == null) continue;

          final text = value.toString().trim();

          if (text.isEmpty) continue;

          subtitleParts.add(
            '${field.label}: ${_displayValue(field, value)}',
          );
        }

        return Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          color: scheme.surfaceContainerHighest.withOpacity(0.45),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: scheme.outlineVariant,
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 7,
            ),
            leading: CircleAvatar(
              backgroundColor:
              scheme.primaryContainer,
              foregroundColor:
              scheme.onPrimaryContainer,
              child: Icon(
                _iconForField(titleField),
                size: 20,
              ),
            ),
            title: Text(
              title.isEmpty ? 'Untitled' : title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: subtitleParts.isEmpty
                ? null
                : Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitleParts.join('  ·  '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ),
            onTap: () => _openForm(
              existing: row,
            ),
            trailing: IconButton(
              tooltip: 'Delete',
              icon: Icon(
                Icons.delete_outline_rounded,
                color: scheme.error,
              ),
              onPressed: () => _delete(row),
            ),
          ),
        );
      },
    );
  }

  String _displayValue(
      CrudFieldConfig field,
      dynamic value,
      ) {
    if (field.type == CrudFieldType.boolean) {
      return value == true ? 'Yes' : 'No';
    }

    if (field.type == CrudFieldType.date) {
      final parsed = DateTime.tryParse(
        value.toString(),
      );

      if (parsed != null) {
        return '${parsed.year}-'
            '${parsed.month.toString().padLeft(2, '0')}-'
            '${parsed.day.toString().padLeft(2, '0')}';
      }
    }

    return value.toString();
  }

  IconData _iconForField(CrudFieldConfig field) {
    switch (field.type) {
      case CrudFieldType.number:
        return Icons.numbers_rounded;

      case CrudFieldType.date:
        return Icons.calendar_month_rounded;

      case CrudFieldType.boolean:
        return Icons.toggle_on_rounded;

      case CrudFieldType.longText:
        return Icons.notes_rounded;

      case CrudFieldType.text:
        return Icons.edit_note_rounded;
    }
  }
}

// ============================================================================
// CRUD FORM
// ============================================================================

class _CrudFormSheet extends StatefulWidget {
  final String title;
  final List<CrudFieldConfig> fields;
  final Map<String, dynamic>? existing;

  const _CrudFormSheet({
    required this.title,
    required this.fields,
    this.existing,
  });

  @override
  State<_CrudFormSheet> createState() =>
      _CrudFormSheetState();
}

class _CrudFormSheetState
    extends State<_CrudFormSheet> {
  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

  final Map<String, dynamic> _booleanValues = {};

  final Map<String, TextEditingController>
  _controllers = {};

  bool _submitting = false;

  bool get _isEditing =>
      widget.existing != null;

  @override
  void initState() {
    super.initState();

    for (final field in widget.fields) {
      final initial =
      widget.existing?[field.key];

      if (field.type == CrudFieldType.boolean) {
        _booleanValues[field.key] =
            initial == true;
      } else {
        _controllers[field.key] =
            TextEditingController(
              text: initial?.toString() ?? '',
            );
      }
    }
  }

  @override
  void dispose() {
    for (final controller
    in _controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  // ============================================================
  // SUBMIT
  // ============================================================

  void _submit() {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final result = <String, dynamic>{};

    for (final field in widget.fields) {
      switch (field.type) {
        case CrudFieldType.boolean:
          result[field.key] =
              _booleanValues[field.key] ?? false;
          break;

        case CrudFieldType.number:
          final text =
          _controllers[field.key]!.text.trim();

          final number = num.tryParse(text);

          if (number == null) {
            return;
          }

          if (number % 1 == 0) {
            result[field.key] =
                number.toInt();
          } else {
            result[field.key] = number;
          }

          break;

        case CrudFieldType.text:
        case CrudFieldType.longText:
        case CrudFieldType.date:
          result[field.key] =
              _controllers[field.key]!.text.trim();
          break;
      }
    }

    Navigator.pop(context, result);
  }

  // ============================================================
  // VALIDATION
  // ============================================================

  String? _validateField(
      CrudFieldConfig field,
      String? value,
      ) {
    final text = value?.trim() ?? '';

    // Required validation
    if (field.required && text.isEmpty) {
      return '${field.label} is required.';
    }

    // Optional empty field
    if (!field.required && text.isEmpty) {
      return null;
    }

    // Text validation
    if (field.type == CrudFieldType.text ||
        field.type == CrudFieldType.longText) {
      if (field.maxLength != null &&
          text.length > field.maxLength!) {
        return '${field.label} must not exceed '
            '${field.maxLength} characters.';
      }

      return null;
    }

    // Number validation
    if (field.type == CrudFieldType.number) {
      final number = num.tryParse(text);

      if (number == null) {
        return 'Enter a valid number.';
      }

      if (field.min != null &&
          number < field.min!) {
        return '${field.label} must be at least '
            '${field.min}.';
      }

      if (field.max != null &&
          number > field.max!) {
        return '${field.label} must not exceed '
            '${field.max}.';
      }

      return null;
    }

    // Date validation
    if (field.type == CrudFieldType.date) {
      final date = DateTime.tryParse(text);

      if (date == null) {
        return 'Select a valid date.';
      }

      return null;
    }

    return null;
  }

  // ============================================================
  // INPUT
  // ============================================================

  Widget _buildInput(
      CrudFieldConfig field,
      ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (field.type == CrudFieldType.boolean) {
      return Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest
              .withOpacity(0.45),
          borderRadius:
          BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant,
          ),
        ),
        child: SwitchListTile(
          contentPadding:
          const EdgeInsets.symmetric(
            horizontal: 14,
          ),
          title: Text(
            field.label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          value:
          _booleanValues[field.key] ?? false,
          activeColor: scheme.primary,
          onChanged: _submitting
              ? null
              : (value) {
            setState(() {
              _booleanValues[field.key] =
                  value;
            });
          },
        ),
      );
    }

    if (field.type == CrudFieldType.date) {
      return TextFormField(
        controller: _controllers[field.key],
        readOnly: true,
        enabled: !_submitting,
        validator: (value) =>
            _validateField(field, value),
        onTap: _submitting
            ? null
            : () => _selectDate(field),
        decoration: InputDecoration(
          labelText: field.label,
          hintText:
          field.hint ?? 'Select a date',
          suffixIcon: const Icon(
            Icons.calendar_today_outlined,
          ),
        ),
      );
    }

    final bool isLongText =
        field.type == CrudFieldType.longText;

    final bool isNumber =
        field.type == CrudFieldType.number;

    return TextFormField(
      controller: _controllers[field.key],
      enabled: !_submitting,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(
        decimal: true,
        signed: false,
      )
          : isLongText
          ? TextInputType.multiline
          : TextInputType.text,
      textCapitalization:
      TextCapitalization.sentences,
      minLines: isLongText ? 3 : 1,
      maxLines: isLongText ? 5 : 1,
      maxLength: field.maxLength,
      validator: (value) =>
          _validateField(field, value),
      decoration: InputDecoration(
        labelText: field.label,
        hintText: field.hint,
        alignLabelWithHint: isLongText,
      ),
    );
  }

  // ============================================================
  // DATE PICKER
  // ============================================================

  Future<void> _selectDate(
      CrudFieldConfig field,
      ) async {
    final controller =
    _controllers[field.key]!;

    DateTime initialDate =
    DateTime.now();

    if (controller.text.isNotEmpty) {
      final existing =
      DateTime.tryParse(controller.text);

      if (existing != null) {
        initialDate = existing;
      }
    }

    final DateTime? picked =
    await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    controller.text =
    '${picked.year}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';

    setState(() {});
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(26),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom:
            MediaQuery.of(context)
                .viewInsets
                .bottom +
                20,
          ),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration:
                      BoxDecoration(
                        color:
                        scheme.outlineVariant,
                        borderRadius:
                        BorderRadius.circular(
                          20,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Header
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration:
                        BoxDecoration(
                          color:
                          scheme.primaryContainer,
                          borderRadius:
                          BorderRadius.circular(
                            13,
                          ),
                        ),
                        child: Icon(
                          _isEditing
                              ? Icons.edit_rounded
                              : Icons.add_rounded,
                          color: scheme
                              .onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isEditing
                                  ? 'Edit item'
                                  : 'Add item',
                              style:
                              const TextStyle(
                                fontSize: 19,
                                fontWeight:
                                FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.title,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // Fields
                  for (final field
                  in widget.fields) ...[
                    _buildInput(field),
                    const SizedBox(height: 14),
                  ],

                  const SizedBox(height: 6),

                  // Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _submitting
                              ? null
                              : () {
                            Navigator.pop(
                              context,
                            );
                          },
                          child:
                          const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _submitting
                              ? null
                              : () async {
                            setState(() {
                              _submitting =
                              true;
                            });

                            _submit();

                            // If validation fails,
                            // allow user to edit again.
                            if (_formKey
                                .currentState!
                                .validate()) {
                              return;
                            }

                            if (mounted) {
                              setState(() {
                                _submitting =
                                false;
                              });
                            }
                          },
                          child: _submitting
                              ? SizedBox(
                            width: 20,
                            height: 20,
                            child:
                            CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme
                                  .onPrimary,
                            ),
                          )
                              : Text(
                            _isEditing
                                ? 'Save changes'
                                : 'Create',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}