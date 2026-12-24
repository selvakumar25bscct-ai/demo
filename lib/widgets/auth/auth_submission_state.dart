import 'package:material_ui/material_ui.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';

/// Shares pending and feedback behavior across authentication forms.
mixin AuthSubmissionState<T extends StatefulWidget> on State<T> {
  bool _isSubmitting = false;

  bool get isSubmitting => _isSubmitting;

  Future<Result<R>?> submit<R>(Future<Result<R>> Function() action) async {
    if (_isSubmitting) return null;

    setState(() => _isSubmitting = true);
    final result = await action();
    if (!mounted) return null;

    setState(() => _isSubmitting = false);
    return result;
  }

  void showFailure(AppException error) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error.message)));
  }

  void showNotice(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
