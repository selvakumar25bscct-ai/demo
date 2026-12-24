import 'package:material_ui/material_ui.dart';

/// Convenience extensions for accessing theme and layout metadata cleanly.
extension BuildContextExtensions on BuildContext {
  ThemeData get theme => Theme.of(this);

  ColorScheme get colorScheme => theme.colorScheme;

  TextTheme get textTheme => theme.textTheme;
}
