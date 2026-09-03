enum CrudFieldType { text, longText, number, date, boolean }

/// Describes one column of a Supabase table so GenericCrudPage can render
/// the right input and read/write the right JSON key.
class CrudFieldConfig {
  final String key; // Supabase column name
  final String label; // shown in the form / list
  final CrudFieldType type;
  final bool required;
  final bool showInList; // show as a subtitle line in the list view

  const CrudFieldConfig({
    required this.key,
    required this.label,
    this.type = CrudFieldType.text,
    this.required = true,
    this.showInList = true,
  });
}