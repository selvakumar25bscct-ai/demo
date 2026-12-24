import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/utils/validators.dart';
import 'package:strayspark/widgets/auth/auth_page.dart';
import 'package:strayspark/widgets/auth/auth_role_field.dart';
import 'package:strayspark/widgets/auth/auth_submission_state.dart';
import 'package:strayspark/widgets/auth/auth_submit_button.dart';
import 'package:strayspark/widgets/auth/auth_text_field.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key, required this.authProvider});

  final AuthProvider authProvider;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen>
    with AuthSubmissionState<RegistrationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<UserRole>> _roleFieldKey =
      GlobalKey<FormFieldState<UserRole>>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final selectedRole = _roleFieldKey.currentState?.value;
    if (selectedRole == null) return;
    final result = await submit(
      () => widget.authProvider.register(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        password: _passwordController.text,
        role: selectedRole,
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
      title: 'Create your account',
      description: 'Join your neighbors in caring for community animals.',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthTextField(
                label: 'Full name',
                icon: Icons.person_outline_rounded,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                controller: _nameController,
                validator: (value) => Validators.isNotBlank(value)
                    ? null
                    : 'Enter your full name.',
              ),
              const SizedBox(height: AppConstants.spacingMd),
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
                label: 'Phone number',
                hint: '+1 555 123 4567',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
                controller: _phoneController,
                validator: (value) => Validators.isValidPhoneNumber(value)
                    ? null
                    : 'Enter a valid phone number.',
              ),
              const SizedBox(height: AppConstants.spacingMd),
              AuthTextField(
                label: 'Password',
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
                label: 'Confirm password',
                icon: Icons.lock_reset_rounded,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                isPassword: true,
                validator: (value) {
                  if (!Validators.isNotBlank(value)) {
                    return 'Confirm your password.';
                  }
                  if (value != _passwordController.text) {
                    return 'Passwords do not match.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.spacingMd),
              AuthRoleField(fieldKey: _roleFieldKey),
              const SizedBox(height: AppConstants.spacingLg),
              AuthSubmitButton(
                label: 'Create account',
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
              const Text('Already have an account?'),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.login),
                child: const Text('Sign in'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
