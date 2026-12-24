import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';

/// Reusable page scaffold enforcing consistent layout and Material 3 styling.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.centerTitle = true,
    this.padding = const .symmetric(horizontal: AppConstants.spacingLg),
    this.floatingActionButton,
    this.actions = const [],
    this.bottomNavigationBar,
  });

  final String title;
  final Widget body;
  final bool centerTitle;
  final EdgeInsetsGeometry padding;
  final Widget? floatingActionButton;
  final List<Widget> actions;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        centerTitle: centerTitle,
        actions: actions,
      ),
      body: SafeArea(
        child: Padding(padding: padding, child: body),
      ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
