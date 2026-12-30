import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';

/// Guided 5-step onboarding setup for new users, reusing the exact same
/// customization cards as `SettingsScreen` so any future app capability
/// configured in Settings stays aligned here automatically.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.isReplay = false});

  final bool isReplay;

  static Future<void> pushReplay(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const OnboardingScreen(isReplay: true),
      ),
    );
  }

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _totalSteps = 5;
  late final PageController _pageController;
  int _currentPage = 0;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goToPage(int index) async {
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    if (ExpressiveMotion.isReduced(context)) {
      _pageController.jumpToPage(index);
      return;
    }
    await _pageController.animateToPage(
      index,
      duration: ExpressiveMotion.emphasizeDuration,
      curve: ExpressiveMotion.spatialCurve,
    );
  }

  Future<void> _finish() async {
    if (_finishing) {
      return;
    }
    setState(() => _finishing = true);
    await HapticFeedback.lightImpact();
    try {
      if (widget.isReplay) {
        if (mounted) {
          Navigator.of(context).pop();
        }
        return;
      }
      await ref
          .read(localAppointmentsDatasourceProvider)
          .setOnboardingCompleted(true);
    } finally {
      if (mounted) {
        setState(() => _finishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            l10n.onboardingStepCounter(
                              _currentPage + 1,
                              _totalSteps,
                            ),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _finishing ? null : _finish,
                            child: Text(l10n.onboardingSkip),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ExpressiveWavyProgressIndicator(
                        value: (_currentPage + 1) / _totalSteps,
                        height: 12,
                        strokeWidth: 4,
                        trackColor: colorScheme.surfaceContainerHighest,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: PageView(
                        controller: _pageController,
                        onPageChanged: (int page) {
                          setState(() => _currentPage = page);
                        },
                        children: const <Widget>[
                          _WelcomeStepPage(),
                          _AccountStepPage(),
                          _WorkspaceStepPage(),
                          _ScheduleAndServicesStepPage(),
                          _VacationsStepPage(),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: ExpressiveGlassSurface(
                            preset: ExpressiveGlassPreset.chrome,
                            borderRadius: PixelShapes.floatingDockBorderRadius,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: colorScheme.shadow.withValues(
                                  alpha: theme.brightness == Brightness.dark
                                      ? 0.40
                                      : 0.14,
                                ),
                                blurRadius: 22,
                                offset: const Offset(0, 8),
                              ),
                            ],
                            child: Row(
                              children: [
                                if (_currentPage > 0)
                                  OutlinedButton.icon(
                                    onPressed: _finishing
                                        ? null
                                        : () => _goToPage(_currentPage - 1),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      size: 18,
                                    ),
                                    label: Text(l10n.onboardingBack),
                                  )
                                else
                                  const SizedBox.shrink(),
                                const Spacer(),
                                FilledButton.icon(
                                  onPressed: _finishing
                                      ? null
                                      : () {
                                          if (_currentPage < _totalSteps - 1) {
                                            _goToPage(_currentPage + 1);
                                          } else {
                                            _finish();
                                          }
                                        },
                                  icon: _finishing
                                      ? const ExpressiveWavyCircularIndicator.compact(
                                          size: 18,
                                        )
                                      : Icon(
                                          _currentPage < _totalSteps - 1
                                              ? Icons.arrow_forward_rounded
                                              : Icons.check_rounded,
                                          size: 18,
                                        ),
                                  label: Text(
                                    _currentPage < _totalSteps - 1
                                        ? l10n.onboardingNext
                                        : l10n.onboardingFinish,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeStepPage extends StatelessWidget {
  const _WelcomeStepPage();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 108),
      children: [
        Center(
          child: Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              borderRadius: PixelShapes.dialogBorderRadius,
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: PixelShapes.dialogBorderRadius,
              child: Image.asset(
                'assets/icon/nudge_logo.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          l10n.onboardingWelcomeTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingWelcomeSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        ExpressiveGroupedSection(
          children: [
            _FeatureHighlightTile(
              icon: Icons.calendar_month_rounded,
              title: l10n.onboardingFeatureAgendaTitle,
              subtitle: l10n.onboardingFeatureAgendaBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.beach_access_rounded,
              title: l10n.onboardingFeatureVacationsTitle,
              subtitle: l10n.onboardingFeatureVacationsBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.chat_bubble_outline_rounded,
              title: l10n.onboardingFeatureWhatsAppTitle,
              subtitle: l10n.onboardingFeatureWhatsAppBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.groups_outlined,
              title: l10n.onboardingFeatureWorkersTitle,
              subtitle: l10n.onboardingFeatureWorkersBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.cloud_sync_outlined,
              title: l10n.onboardingFeatureSyncTitle,
              subtitle: l10n.onboardingFeatureSyncBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.palette_outlined,
              title: l10n.onboardingFeatureThemeTitle,
              subtitle: l10n.onboardingFeatureThemeBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.lock_outline_rounded,
              title: l10n.onboardingFeatureSecurityTitle,
              subtitle: l10n.onboardingFeatureSecurityBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.description_outlined,
              title: l10n.onboardingFeatureTemplatesExportsTitle,
              subtitle: l10n.onboardingFeatureTemplatesExportsBody,
            ),
            _FeatureHighlightTile(
              icon: Icons.widgets_outlined,
              title: l10n.onboardingFeatureWidgetsWebTitle,
              subtitle: l10n.onboardingFeatureWidgetsWebBody,
            ),
          ],
        ),
      ],
    );
  }
}

class _FeatureHighlightTile extends StatelessWidget {
  const _FeatureHighlightTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExpressiveIconBadge(
            icon: icon,
            backgroundColor: colorScheme.primaryContainer,
            foregroundColor: colorScheme.onPrimaryContainer,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountStepPage extends ConsumerWidget {
  const _AccountStepPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 108),
      children: [
        Center(
          child: CircleAvatar(
            radius: 34,
            backgroundColor: colorScheme.primaryContainer,
            foregroundColor: colorScheme.onPrimaryContainer,
            child: Icon(
              auth.isSignedIn
                  ? Icons.verified_user_rounded
                  : Icons.cloud_outlined,
              size: 34,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.onboardingAccountTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingAccountSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        if (auth.isSignedIn && user != null)
          Card(
            color: colorScheme.primaryContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: colorScheme.primaryContainer,
                        foregroundColor: colorScheme.onPrimaryContainer,
                        child:
                            (user.photoUrl != null &&
                                user.photoUrl!.trim().isNotEmpty)
                            ? ClipOval(
                                child: Image.network(
                                  user.photoUrl!,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.person_rounded),
                                ),
                              )
                            : Text(
                                (user.displayName ?? user.email).isNotEmpty
                                    ? (user.displayName ?? user.email)[0]
                                          .toUpperCase()
                                    : 'G',
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.onboardingAccountConnectedTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              user.displayName ?? user.email,
                              style: theme.textTheme.bodyMedium,
                            ),
                            Text(
                              user.email,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.check_circle_rounded,
                        color: colorScheme.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.onboardingAccountConnectedSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: auth.isLoading
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            ref
                                .read(authControllerProvider.notifier)
                                .switchAccount();
                          },
                    icon: const Icon(Icons.switch_account_outlined, size: 18),
                    label: Text(l10n.switchAccount),
                  ),
                ],
              ),
            ),
          )
        else ...[
          FilledButton.icon(
            onPressed: auth.isLoading
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    ref.read(authControllerProvider.notifier).signIn();
                  },
            icon: auth.isLoading
                ? const ExpressiveWavyCircularIndicator.compact(size: 18)
                : const Icon(Icons.login_rounded),
            label: Text(l10n.connectWithGoogle),
          ),
          if (auth.errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              auth.errorMessage!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.45,
              ),
              borderRadius: PixelShapes.inputBorderRadius,
            ),
            child: Text(
              l10n.onboardingContinueOffline,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _WorkspaceStepPage extends StatelessWidget {
  const _WorkspaceStepPage();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.onboardingWorkspaceTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.onboardingWorkspaceSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const ClientLabelCustomizationCard(),
        const SizedBox(height: 14),
        const MultiWorkerCustomizationCard(),
      ],
    );
  }
}

class _ScheduleAndServicesStepPage extends StatelessWidget {
  const _ScheduleAndServicesStepPage();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.onboardingSetupMoreTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.onboardingSetupMoreSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const ServicesCustomizationCard(),
        const SizedBox(height: 14),
        const ScheduleCustomizationCard(),
      ],
    );
  }
}

class _VacationsStepPage extends StatelessWidget {
  const _VacationsStepPage();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.onboardingVacationsTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.onboardingVacationsSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const NonWorkingPeriodsCustomizationCard(),
        const SizedBox(height: 14),
        const AppearanceCustomizationCard(compact: true),
        const SizedBox(height: 14),
        const SecurityCustomizationCard(compact: true),
        const SizedBox(height: 14),
        const WidgetsCustomizationCard(),
        const SizedBox(height: 14),
        const SupporterBadgeCard(),
        const SizedBox(height: 14),
        const WebCompanionCard(),
        const SizedBox(height: 14),
        const AppUpdatesCustomizationCard(compact: true),
      ],
    );
  }
}
