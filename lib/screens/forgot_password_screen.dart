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

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.authProvider});

  final AuthProvider authProvider;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with AuthSubmissionState<ForgotPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final result = await submit(
      () => widget.authProvider.requestPasswordRecovery(
        _emailController.text.trim(),
      ),
    );
    if (!mounted || result == null) return;
    switch (result) {
      case Success<void>():
        showNotice('If an account exists, a recovery code has been emailed.');
        Navigator.of(context).pushNamed(AppRoutes.resetPassword);
      case Failure<void>(:final error):
        showFailure(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Forgot password?',
      description:
          'Enter the email address on your account to receive a secure '
          'recovery code.',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthTextField(
                label: 'Email',
                hint: 'you@example.com',
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.email],
                controller: _emailController,
                validator: (value) => Validators.isValidEmail(value)
                    ? null
                    : 'Enter a valid email address.',
              ),
              const SizedBox(height: AppConstants.spacingLg),
              AuthSubmitButton(
                label: 'Send recovery link',
                icon: Icons.mark_email_read_outlined,
                isLoading: isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppConstants.spacingSm),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.resetPassword),
          child: const Text('Already have a reset code? Reset password'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.login),
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}
