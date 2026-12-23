import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/agenda_screen.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/appointments/presentation/screens/archive_screen.dart';
import 'package:nudge/features/appointments/presentation/widgets/tomorrow_reminders_sheet.dart';
import 'package:nudge/features/clients/presentation/screens/clients_screen.dart';
import 'package:nudge/features/security/presentation/security_controller.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/presentation/screens/settings_screen.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:nudge/features/updates/presentation/widgets/app_update_dialog.dart';
import 'package:nudge/features/widgets/home_widget_sync_service.dart';

/// Index of the currently active top-level navigation tab in [HomeShellScreen].
final activeShellTabIndexProvider = StateProvider<int>((Ref ref) => 0);

/// Top-level Pixel Material 3 navigation shell connecting Schedule/Agenda,
/// Archive, Clients, and Settings, with system back navigation and Android
/// predictive-back gesture preview back to Schedule/Agenda.
class HomeShellScreen extends ConsumerStatefulWidget {
  const HomeShellScreen({super.key, this.initialIndex = 0, this.tabsOverride});

  final int initialIndex;
  final List<Widget>? tabsOverride;

  /// Returns the extra bottom clearance introduced by the compact floating
  /// navigation pill above the system navigation inset (`0` when using
  /// [NavigationRail] or when no floating pill is present).
  static double floatingNavBarExtraBottomInset(BuildContext context) {
    final paddingBottom = MediaQuery.paddingOf(context).bottom;
    final viewPaddingBottom = MediaQuery.viewPaddingOf(context).bottom;
    return (paddingBottom - viewPaddingBottom).clamp(0.0, 200.0);
  }

  @override
  ConsumerState<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends ConsumerState<HomeShellScreen>
    with WidgetsBindingObserver {
  static const List<Widget> _defaultTabs = <Widget>[
    AgendaScreen(),
    ArchiveScreen(),
    ClientsScreen(),
    SettingsScreen(),
  ];

  late int _selectedIndex;
  double _backPreviewProgress = 0.0;
  SwipeEdge _backSwipeEdge = SwipeEdge.left;
  bool _backGestureActive = false;
  HomeWidgetAction? _deferredWidgetAction;

  List<Widget> get _tabs => widget.tabsOverride ?? _defaultTabs;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex.clamp(0, _defaultTabs.length - 1);
    WidgetsBinding.instance.addObserver(this);
    final widgetService = ref.read(homeWidgetSyncServiceProvider);
    widgetService.listenForActions(_handleWidgetAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(activeShellTabIndexProvider.notifier).state = _selectedIndex;
      _maybeShowInstallPrompt();
      unawaited(_checkInitialWidgetAction());
    });
  }

  Future<void> _checkInitialWidgetAction() async {
    final pending = await ref
        .read(homeWidgetSyncServiceProvider)
        .consumePendingAction();
    if (pending != null && mounted) {
      _handleWidgetAction(pending);
    }
  }

  void _handleWidgetAction(HomeWidgetAction action) {
    if (!mounted) {
      return;
    }
    final isLocked = ref.read(securityLockControllerProvider).isLocked;
    if (isLocked) {
      _deferredWidgetAction = action;
      return;
    }
    _deferredWidgetAction = null;
    _selectTab(0, haptic: false);
    final today = DateFormatters.startOfDay(DateTime.now());
    ref.read(selectedDateProvider.notifier).state = today;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      switch (action) {
        case HomeWidgetAction.openAgenda:
          break;
        case HomeWidgetAction.newAppointment:
          unawaited(AppointmentFormSheet.show(context, initialDate: today));
          break;
        case HomeWidgetAction.tomorrowReminders:
          unawaited(TomorrowRemindersSheet.show(context));
          break;
      }
    });
  }

  void _maybeShowInstallPrompt() {
    if (!mounted) {
      return;
    }
    final pendingTag = ref
        .read(appUpdateControllerProvider)
        .pendingInstallPromptTag;
    if (pendingTag == null) {
      return;
    }
    final tag = ref
        .read(appUpdateControllerProvider.notifier)
        .consumeInstallPrompt();
    if (tag == null || AppUpdateDialog.isOpen) {
      return;
    }
    unawaited(AppUpdateDialog.show(context, installReadyPrompt: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool get _canInterceptTabPredictiveBack {
    if (!mounted || _selectedIndex == 0) {
      return false;
    }
    return ModalRoute.of(context)?.isCurrent ?? false;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_canInterceptTabPredictiveBack) {
      return false;
    }
    setState(() {
      _backGestureActive = true;
      _backPreviewProgress = backEvent.progress;
      _backSwipeEdge = backEvent.swipeEdge;
    });
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (!_backGestureActive || !mounted) {
      return;
    }
    setState(() {
      _backPreviewProgress = backEvent.progress;
      _backSwipeEdge = backEvent.swipeEdge;
    });
  }

  @override
  void handleCancelBackGesture() {
    if (!_backGestureActive || !mounted) {
      return;
    }
    setState(() {
      _backGestureActive = false;
      _backPreviewProgress = 0.0;
    });
  }

  void _selectTab(int index, {bool haptic = true}) {
    if (!mounted || index == _selectedIndex) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (haptic) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _backGestureActive = false;
      _backPreviewProgress = 0.0;
      _selectedIndex = index;
    });
    ref.read(activeShellTabIndexProvider.notifier).state = index;
  }

  @override
  void handleCommitBackGesture() {
    if (!_backGestureActive || !mounted) {
      return;
    }
    _selectTab(0);
  }

  void _switchToTab(int index) {
    _selectTab(index);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(homeWidgetAutoSyncProvider);
    ref.listen<bool>(
      securityLockControllerProvider.select(
        (SecurityLockState s) => s.isLocked,
      ),
      (bool? previous, bool next) {
        if (previous == true && !next && _deferredWidgetAction != null) {
          final pending = _deferredWidgetAction!;
          _deferredWidgetAction = null;
          _handleWidgetAction(pending);
        }
      },
    );
    ref.listen<String?>(
      appUpdateControllerProvider.select(
        (AppUpdateState s) => s.pendingInstallPromptTag,
      ),
      (String? previous, String? next) {
        if (next != null) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _maybeShowInstallPrompt(),
          );
        }
      },
    );

    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final prefs = ref.watch(appPreferencesProvider).valueOrNull;
    final clientsLabel =
        prefs?.clientLabelPlural ?? AppConstants.defaultClientLabelPlural;
    final tabs = _tabs;
    final previewActive =
        _backGestureActive && _backPreviewProgress > 0 && _selectedIndex != 0;
    final t = previewActive ? _backPreviewProgress.clamp(0.0, 1.0) : 0.0;
    final swipeDirection = _backSwipeEdge == SwipeEdge.left ? 1.0 : -1.0;
    final reducedMotion = ExpressiveMotion.isReduced(context);

    final contentStack = Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < tabs.length; i++)
          if (i == 0)
            Offstage(
              offstage: _selectedIndex != 0 && !previewActive,
              child: ExcludeFocus(
                excluding: _selectedIndex != 0,
                child: TickerMode(
                  enabled: _selectedIndex == 0,
                  child: Transform.scale(
                    scale: (_selectedIndex == 0 || reducedMotion)
                        ? 1.0
                        : (0.96 + 0.04 * t),
                    child: Opacity(
                      opacity: _selectedIndex == 0 ? 1.0 : (0.72 + 0.28 * t),
                      child: tabs[0],
                    ),
                  ),
                ),
              ),
            )
          else
            Offstage(
              offstage: _selectedIndex != i,
              child: ExcludeFocus(
                excluding: _selectedIndex != i,
                child: TickerMode(
                  enabled: _selectedIndex == i,
                  child: Transform.translate(
                    offset:
                        (_selectedIndex == i && previewActive && !reducedMotion)
                        ? Offset(swipeDirection * 28.0 * t, 0)
                        : Offset.zero,
                    child: Transform.scale(
                      scale:
                          (_selectedIndex == i &&
                              previewActive &&
                              !reducedMotion)
                          ? (1.0 - 0.12 * t)
                          : 1.0,
                      child: Opacity(
                        opacity:
                            (_selectedIndex == i &&
                                previewActive &&
                                reducedMotion)
                            ? (1.0 - 0.35 * t)
                            : 1.0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              (_selectedIndex == i &&
                                      previewActive &&
                                      !reducedMotion)
                                  ? 28.0 * t
                                  : 0.0,
                            ),
                            boxShadow:
                                (_selectedIndex == i &&
                                    previewActive &&
                                    !reducedMotion)
                                ? <BoxShadow>[
                                    BoxShadow(
                                      color: colorScheme.shadow.withValues(
                                        alpha: 0.22 * t,
                                      ),
                                      blurRadius: 24.0,
                                      spreadRadius: 2.0,
                                    ),
                                  ]
                                : const <BoxShadow>[],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              (_selectedIndex == i &&
                                      previewActive &&
                                      !reducedMotion)
                                  ? 28.0 * t
                                  : 0.0,
                            ),
                            child: tabs[i],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      ],
    );

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop || _selectedIndex == 0) {
          return;
        }
        _selectTab(0);
      },
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final useRail = constraints.maxWidth >= 600;
          final extendedRail = constraints.maxWidth >= 840;

          return Scaffold(
            extendBody: !useRail,
            resizeToAvoidBottomInset: false,
            body: Row(
              children: [
                if (useRail) ...[
                  SafeArea(
                    right: false,
                    child: NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _switchToTab,
                      extended: extendedRail,
                      labelType: extendedRail
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      destinations: <NavigationRailDestination>[
                        NavigationRailDestination(
                          icon: const Icon(Icons.calendar_month_outlined),
                          selectedIcon: const Icon(
                            Icons.calendar_month_rounded,
                          ),
                          label: Text(l10n.navAgenda),
                        ),
                        NavigationRailDestination(
                          icon: const Icon(Icons.history_outlined),
                          selectedIcon: const Icon(Icons.history_rounded),
                          label: Text(l10n.navArchive),
                        ),
                        NavigationRailDestination(
                          icon: const Icon(Icons.people_outline_rounded),
                          selectedIcon: const Icon(Icons.people_rounded),
                          label: Text(clientsLabel),
                        ),
                        NavigationRailDestination(
                          icon: const Icon(Icons.tune_outlined),
                          selectedIcon: const Icon(Icons.tune_rounded),
                          label: Text(l10n.navSettings),
                        ),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                ],
                Expanded(child: contentStack),
              ],
            ),
            bottomNavigationBar: useRail
                ? null
                : SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: ExpressiveFloatingNavBar(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: _switchToTab,
                        items: <ExpressiveFloatingNavItem>[
                          ExpressiveFloatingNavItem(
                            icon: Icons.calendar_month_outlined,
                            selectedIcon: Icons.calendar_month_rounded,
                            label: l10n.navAgenda,
                          ),
                          ExpressiveFloatingNavItem(
                            icon: Icons.history_outlined,
                            selectedIcon: Icons.history_rounded,
                            label: l10n.navArchive,
                          ),
                          ExpressiveFloatingNavItem(
                            icon: Icons.people_outline_rounded,
                            selectedIcon: Icons.people_rounded,
                            label: clientsLabel,
                          ),
                          ExpressiveFloatingNavItem(
                            icon: Icons.tune_outlined,
                            selectedIcon: Icons.tune_rounded,
                            label: l10n.navSettings,
                          ),
                        ],
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
