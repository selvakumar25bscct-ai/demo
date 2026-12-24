import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/utils/validators.dart';
import 'package:strayspark/widgets/auth/auth_page.dart';
import 'package:strayspark/widgets/auth/auth_submission_state.dart';
import 'package:strayspark/widgets/auth/auth_submit_button.dart';
import 'package:strayspark/widgets/auth/auth_text_field.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.authProvider});

  final AuthProvider authProvider;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen>
    with AuthSubmissionState<ResetPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final result = await submit(
      () => widget.authProvider.resetPassword(
        code: _codeController.text.trim(),
        newPassword: _passwordController.text,
      ),
    );
    if (!mounted || result == null) return;
    switch (result) {
      case Success<void>():
        Navigator.of(context)
            .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset. Sign in again.')),
        );
      case Failure<void>(:final error):
        showFailure(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Reset your password',
      description: 'Enter the reset code and choose a new password.',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthTextField(
                label: 'Reset code',
                icon: Icons.mark_email_read_outlined,
                textInputAction: TextInputAction.next,
                controller: _codeController,
                validator: (value) => Validators.isNotBlank(value)
                    ? null
                    : 'Enter your reset code.',
              ),
              const SizedBox(height: AppConstants.spacingMd),
              AuthTextField(
                label: 'New password',
                icon: Icons.lock_outline_rounded,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                controller: _passwordController,
                isPassword: true,
                validator: (value) => Validators.isValidPassword(value)
                    ? null
                    : 'Use at least 8 characters.',
              ),
              const SizedBox(height: AppConstants.spacingMd),
              AuthTextField(
                label: 'Confirm new password',
                icon: Icons.lock_reset_rounded,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                isPassword: true,
                validator: (value) {
                  if (!Validators.isNotBlank(value)) {
                    return 'Confirm your new password.';
                  }
                  if (value != _passwordController.text) {
                    return 'Passwords do not match.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.spacingLg),
              AuthSubmitButton(
                label: 'Reset password',
                icon: Icons.check_rounded,
                isLoading: isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppConstants.spacingSm),
        TextButton(
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.login),
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}
