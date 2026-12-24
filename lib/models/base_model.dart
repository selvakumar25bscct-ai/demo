/// Base contract for immutable domain and data models.
///
/// Concrete models must stay free of UI and database driver imports.
abstract interface class BaseModel {
  String get id;

  String? validate();

  Map<String, Object?> toJson();

  Map<String, Object?> toDatabaseRow();
}
