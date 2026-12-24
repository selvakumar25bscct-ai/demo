import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';

enum OnboardingIllustrationType {
  welcome,
  feedingPoints,
  volunteerScheduling,
  feedingActivities,
  foodSupplies,
}

class OnboardingIllustration extends StatelessWidget {
  const OnboardingIllustration({super.key, required this.type});

  final OnboardingIllustrationType type;

  String get _description => switch (type) {
    OnboardingIllustrationType.welcome =>
      'A paw print surrounded by community care',
    OnboardingIllustrationType.feedingPoints =>
      'A feeding point marked on a neighborhood map',
    OnboardingIllustrationType.volunteerScheduling =>
      'Volunteers coordinating a care schedule',
    OnboardingIllustrationType.feedingActivities =>
      'A record of completed animal feeding visits',
    OnboardingIllustrationType.foodSupplies =>
      'Shared food supplies ready for community animals',
  };

  IconData get _firstIcon => switch (type) {
    OnboardingIllustrationType.welcome => Icons.location_on_rounded,
    OnboardingIllustrationType.feedingPoints => Icons.place_rounded,
    OnboardingIllustrationType.volunteerScheduling =>
      Icons.calendar_month_rounded,
    OnboardingIllustrationType.feedingActivities => Icons.task_alt_rounded,
    OnboardingIllustrationType.foodSupplies => Icons.inventory_2_rounded,
  };

  String get _firstLabel => switch (type) {
    OnboardingIllustrationType.welcome => 'Nearby care',
    OnboardingIllustrationType.feedingPoints => 'Feeding points',
    OnboardingIllustrationType.volunteerScheduling => 'Care schedule',
    OnboardingIllustrationType.feedingActivities => 'Visit logged',
    OnboardingIllustrationType.foodSupplies => 'Food supplies',
  };

  IconData get _secondIcon => switch (type) {
    OnboardingIllustrationType.welcome => Icons.volunteer_activism_rounded,
    OnboardingIllustrationType.feedingPoints => Icons.restaurant_rounded,
    OnboardingIllustrationType.volunteerScheduling => Icons.groups_rounded,
    OnboardingIllustrationType.feedingActivities => Icons.auto_graph_rounded,
    OnboardingIllustrationType.foodSupplies => Icons.shopping_basket_rounded,
  };

  String get _secondLabel => switch (type) {
    OnboardingIllustrationType.welcome => 'Kind neighbors',
    OnboardingIllustrationType.feedingPoints => 'Fresh meals',
    OnboardingIllustrationType.volunteerScheduling => 'Join a team',
    OnboardingIllustrationType.feedingActivities => 'Growing impact',
    OnboardingIllustrationType.foodSupplies => 'Ready to share',
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: _description,
      image: true,
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 1.35,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              final mascotSize = width * 0.38;

              return ClipRRect(
                borderRadius: BorderRadius.circular(AppConstants.radiusLg),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colorScheme.primaryContainer,
                        colorScheme.surfaceContainerLow,
                      ],
                    ),
                  ),
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        top: -width * 0.16,
                        right: -width * 0.04,
                        child: _DecorationCircle(
                          size: width * 0.48,
                          color: colorScheme.secondaryContainer.withValues(
                            alpha: 0.75,
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -width * 0.28,
                        left: -width * 0.08,
                        child: _DecorationCircle(
                          size: width * 0.58,
                          color: colorScheme.primary.withValues(alpha: 0.07),
                        ),
                      ),
                      Center(
                        child: Container(
                          width: mascotSize,
                          height: mascotSize,
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: colorScheme.shadow.withValues(
                                  alpha: 0.09,
                                ),
                                blurRadius: 28,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.pets_rounded,
                                size: mascotSize * 0.48,
                                color: colorScheme.primary,
                              ),
                              Icon(
                                Icons.favorite_rounded,
                                size: mascotSize * 0.15,
                                color: colorScheme.secondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: width * 0.045,
                        top: height * 0.12,
                        child: _IllustrationBadge(
                          icon: _firstIcon,
                          label: _firstLabel,
                          color: colorScheme.primary,
                        ),
                      ),
                      Positioned(
                        right: width * 0.045,
                        bottom: height * 0.12,
                        child: _IllustrationBadge(
                          icon: _secondIcon,
                          label: _secondLabel,
                          color: colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DecorationCircle extends StatelessWidget {
  const _DecorationCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

class _IllustrationBadge extends StatelessWidget {
  const _IllustrationBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: label,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: colorScheme.surface,
          shape: BoxShape.circle,
          border: Border.all(color: colorScheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.07),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Icon(icon, size: AppConstants.iconSizeMd, color: color),
      ),
    );
  }
}
