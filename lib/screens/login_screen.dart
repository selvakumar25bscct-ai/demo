import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/utils/validators.dart';
import 'package:strayspark/widgets/auth/auth_page.dart';
import 'package:strayspark/widgets/auth/auth_submission_state.dart';
import 'package:strayspark/widgets/auth/auth_submit_button.dart';
import 'package:strayspark/widgets/auth/auth_text_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authProvider});

  final AuthProvider authProvider;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with AuthSubmissionState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final result = await submit(
      () => widget.authProvider.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );
    if (!mounted || result == null) return;
    switch (result) {
      case Success<AuthSession>(:final value):
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.dashboardFor(value.user.role),
          (_) => false,
        );
      case Failure<AuthSession>(:final error):
        showFailure(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Welcome back',
      description: 'Sign in to keep caring for animals in your community.',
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
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                controller: _emailController,
                validator: (value) => Validators.isValidEmail(value)
                    ? null
                    : 'Enter a valid email address.',
              ),
              const SizedBox(height: AppConstants.spacingMd),
              AuthTextField(
                label: 'Password',
                icon: Icons.lock_outline_rounded,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                controller: _passwordController,
                isPassword: true,
                validator: (value) => Validators.isNotBlank(value)
                    ? null
                    : 'Enter your password.',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.forgotPassword),
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              AuthSubmitButton(
                label: 'Sign in',
                icon: Icons.arrow_forward_rounded,
                isLoading: isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppConstants.spacingMd),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text("New to StraySpark?"),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.registration),
                child: const Text('Create account'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
