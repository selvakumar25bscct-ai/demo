import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/widgets/brand_mark.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';
import 'package:strayspark/widgets/onboarding_illustration.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onboardingProvider});

  final OnboardingProvider onboardingProvider;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_OnboardingStep> _steps = [
    _OnboardingStep(
      title: 'Find nearby feeding points',
      description:
          'Discover trusted places where community animals are fed and cared '
          'for.',
      illustration: OnboardingIllustrationType.feedingPoints,
    ),
    _OnboardingStep(
      title: 'Make volunteering fit your day',
      description:
          'Choose a time that works, join a team, and coordinate care '
          'together.',
      illustration: OnboardingIllustrationType.volunteerScheduling,
    ),
    _OnboardingStep(
      title: 'See the difference you make',
      description:
          'Log feeding visits and follow the care your community provides.',
      illustration: OnboardingIllustrationType.feedingActivities,
    ),
    _OnboardingStep(
      title: 'Keep food ready to share',
      description:
          'Track shared supplies and know when a feeding point needs a '
          'refill.',
      illustration: OnboardingIllustrationType.foodSupplies,
    ),
  ];

  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isCompleting = false;
  String? _errorMessage;

  bool get _isLastPage => _currentPage == _steps.length - 1;

  void _handlePageChanged(int page) {
    setState(() {
      _currentPage = page;
      _errorMessage = null;
    });
  }

  Future<void> _nextOrFinish() async {
    if (_isCompleting) return;

    if (_isLastPage) {
      await _finishOnboarding();
      return;
    }

    await _pageController.nextPage(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _finishOnboarding() async {
    if (_isCompleting) return;
    setState(() {
      _isCompleting = true;
      _errorMessage = null;
    });

    final result = await widget.onboardingProvider.markCompleted();
    if (!mounted) return;

    switch (result) {
      case Success<void>():
        Navigator.of(context).pushReplacementNamed(AppRoutes.home);
      case Failure<void>(:final error):
        setState(() {
          _isCompleting = false;
          _errorMessage = error.message;
        });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppConstants.spacingLg,
            AppConstants.spacingSm,
            AppConstants.spacingLg,
            AppConstants.spacingMd,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const CompactBrandMark(showName: false),
                  const Spacer(),
                  Text(
                    '${_currentPage + 1} of ${_steps.length}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _steps.length,
                  onPageChanged: _handlePageChanged,
                  itemBuilder: (context, index) {
                    return _OnboardingPage(step: _steps[index]);
                  },
                ),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              _PageIndicator(count: _steps.length, selectedIndex: _currentPage),
              if (_errorMessage case final message?) ...[
                const SizedBox(height: AppConstants.spacingSm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppConstants.spacingSm),
              Row(
                children: [
                  TextButton(
                    onPressed: _isCompleting ? null : _finishOnboarding,
                    child: const Text('Skip'),
                  ),
                  const SizedBox(width: AppConstants.spacingSm),
                  Expanded(
                    child: FilledButton(
                      onPressed: _isCompleting ? null : _nextOrFinish,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: _isCompleting
                            ? AppLoadingIndicator(
                                key: const ValueKey('saving'),
                                size: AppConstants.iconSizeSm,
                                color: theme.colorScheme.onPrimary,
                              )
                            : Row(
                                key: ValueKey(_isLastPage ? 'finish' : 'next'),
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      _isLastPage ? 'Get Started' : 'Next',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: AppConstants.spacingSm),
                                  Icon(
                                    _isLastPage
                                        ? Icons.check_rounded
                                        : Icons.arrow_forward_rounded,
                                    size: AppConstants.iconSizeSm,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.step});

  final _OnboardingStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        vertical: AppConstants.spacingSm,
        horizontal: AppConstants.spacingXs,
      ),
      child: Column(
        children: [
          OnboardingIllustration(type: step.illustration),
          const SizedBox(height: AppConstants.spacingLg),
          Text(
            step.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppConstants.spacingSm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              step.description,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.count, required this.selectedIndex});

  final int count;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Onboarding step ${selectedIndex + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(count, (index) {
          final isSelected = index == selectedIndex;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            width: isSelected ? 24 : 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: isSelected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(AppConstants.radiusPill),
            ),
          );
        }),
      ),
    );
  }
}

class _OnboardingStep {
  const _OnboardingStep({
    required this.title,
    required this.description,
    required this.illustration,
  });

  final String title;
  final String description;
  final OnboardingIllustrationType illustration;
}
