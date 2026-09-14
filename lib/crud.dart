import 'package:flutter/material.dart';

enum CrudFieldType {
  text,
  longText,
  number,
  date,
  boolean,
}

/// Configuration for one field in a GenericCrudPage.
class CrudFieldConfig {
  final String key;
  final String label;
  final CrudFieldType type;

  /// Whether the user must provide a value.
  final bool required;

  /// Whether this field should appear in the list below the title.
  final bool showInList;

  /// Optional hint shown inside the input.
  final String? hint;

  /// Minimum numeric value.
  final num? min;

  /// Maximum numeric value.
  final num? max;

  /// Maximum number of characters for text fields.
  final int? maxLength;

  const CrudFieldConfig({
    required this.key,
    required this.label,
    this.type = CrudFieldType.text,
    this.required = true,
    this.showInList = true,
    this.hint,
    this.min,
    this.max,
    this.maxLength,
  });
}