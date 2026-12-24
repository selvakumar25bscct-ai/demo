import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/widgets/brand_mark.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onboardingProvider,
    required this.authProvider,
  });

  final OnboardingProvider onboardingProvider;
  final AuthProvider authProvider;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCompletion(showSplashDelay: true));
  }

  Future<void> _loadCompletion({bool showSplashDelay = false}) async {
    if (showSplashDelay) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
    }
    if (!mounted) return;

    final authResult = await widget.authProvider.restoreSession();
    if (!mounted) return;
    if (authResult.errorOrNull case final error?) {
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
      return;
    }

    final result = await widget.onboardingProvider.loadCompletion();
    if (!mounted) return;

    switch (result) {
      case Success<bool>(:final value):
        final user = widget.authProvider.currentUser;
        final destination = user != null
            ? AppRoutes.dashboardFor(user.role)
            : value
            ? AppRoutes.home
            : AppRoutes.welcome;
        Navigator.of(context).pushReplacementNamed(destination);
      case Failure<bool>(:final error):
        setState(() {
          _errorMessage = error.message;
          _isLoading = false;
        });
    }
  }

  void _retry() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    unawaited(_loadCompletion());
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLow,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.spacingLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(subtitle: AppConstants.tagline),
                const SizedBox(height: AppConstants.spacingXl),
                if (_isLoading)
                  const AppLoadingIndicator(message: 'Loading StraySpark')
                else
                  AppErrorState(
                    title: 'Unable to start StraySpark',
                    message: _errorMessage!,
                    onRetry: _retry,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
