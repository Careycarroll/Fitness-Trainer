import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/layout_breakpoints.dart';
import '../widgets/active_timer_mini_bar.dart';
import '../widgets/ai/ai_coach_drawer.dart';
import '../widgets/command_palette_dialog.dart';
import 'more_sheet.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  static final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  static void openAiCoach(BuildContext context) {
    final state = scaffoldKey.currentState ?? Scaffold.maybeOf(context);
    if (state != null) {
      state.openEndDrawer();
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SizedBox(height: 580, child: AiCoachDrawer()),
    );
  }

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String get location => widget.location;
  Widget get child => widget.child;

  int get _compactSelectedIndex {
    if (location.startsWith('/plan')) return 1;
    if (location.startsWith('/trends')) return 2;
    if (location.startsWith('/settings') ||
        location.startsWith('/catalog') ||
        location.startsWith('/templates') ||
        location.startsWith('/meals')) {
      return 3;
    }
    return 0;
  }

  int get _railSelectedIndex {
    if (location.startsWith('/plan')) return 1;
    if (location.startsWith('/trends')) return 2;
    if (location.startsWith('/catalog')) return 3;
    if (location.startsWith('/templates')) return 4;
    if (location.startsWith('/meals')) return 5;
    if (location.startsWith('/settings')) return 6;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final layout = LayoutBreakpoints.of(context);
    final isShortLandscape = layout == AppLayoutClass.shortLandscape;
    final useRail = layout != AppLayoutClass.portrait;
    final mod = shortcutPrefix();
    if (useRail) {
      final rail = NavigationRail(
        minWidth: isShortLandscape ? 56 : 72,
        scrollable: isShortLandscape,
        selectedIndex: _railSelectedIndex,
        labelType: isShortLandscape
            ? NavigationRailLabelType.none
            : NavigationRailLabelType.all,
        leading: Padding(
          padding: EdgeInsets.only(
            top: isShortLandscape ? 4 : 8,
            bottom: isShortLandscape ? 4 : 8,
          ),
          child: IconButton.filledTonal(
            visualDensity: isShortLandscape ? VisualDensity.compact : null,
            tooltip: 'Command Palette (${mod}K)',
            icon: Icon(Icons.search, size: isShortLandscape ? 20 : 24),
            onPressed: () => showCommandPalette(
              context,
              router: GoRouter.of(context),
            ),
          ),
        ),
        trailing: isShortLandscape
            ? IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'AI Coach',
                icon: const Icon(Icons.auto_awesome_outlined, size: 20),
                onPressed: () => AppShell.openAiCoach(context),
              )
            : Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: IconButton(
                      tooltip: 'AI Coach',
                      icon: const Icon(Icons.auto_awesome_outlined),
                      onPressed: () => AppShell.openAiCoach(context),
                    ),
                  ),
                ),
              ),
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/');
            case 1:
              context.go('/plan');
            case 2:
              context.go('/trends');
            case 3:
              context.go('/catalog');
            case 4:
              context.go('/templates');
            case 5:
              context.go('/meals');
            case 6:
              context.go('/settings');
          }
        },
        destinations: [
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Log (${mod}1)',
              child: const Icon(Icons.calendar_today_outlined),
            ),
            selectedIcon: const Icon(Icons.calendar_today),
            label: const Text('Log'),
          ),
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Plan (${mod}2)',
              child: const Icon(Icons.event_note_outlined),
            ),
            selectedIcon: const Icon(Icons.event_note),
            label: const Text('Plan'),
          ),
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Trends (${mod}3)',
              child: const Icon(Icons.show_chart_outlined),
            ),
            selectedIcon: const Icon(Icons.show_chart),
            label: const Text('Trends'),
          ),
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Catalog (${mod}4)',
              child: const Icon(Icons.fitness_center_outlined),
            ),
            selectedIcon: const Icon(Icons.fitness_center),
            label: const Text('Catalog'),
          ),
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Templates (${mod}5)',
              child: const Icon(Icons.bookmarks_outlined),
            ),
            selectedIcon: const Icon(Icons.bookmarks),
            label: const Text('Templates'),
          ),
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Meals (${mod}6)',
              child: const Icon(Icons.restaurant_outlined),
            ),
            selectedIcon: const Icon(Icons.restaurant),
            label: const Text('Meals'),
          ),
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Settings (${mod}7)',
              child: const Icon(Icons.settings_outlined),
            ),
            selectedIcon: const Icon(Icons.settings),
            label: const Text('Settings'),
          ),
        ],
      );

      return Scaffold(
        key: AppShell.scaffoldKey,
        endDrawer: const AiCoachDrawer(),
        body: Row(
          children: [
            if (isShortLandscape)
              SafeArea(right: false, top: false, bottom: false, child: rail)
            else
              rail,
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  Expanded(child: child),
                  const ActiveTimerMiniBar(),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      key: AppShell.scaffoldKey,
      endDrawer: const AiCoachDrawer(),
      body: Column(
        children: [
          Expanded(child: child),
          const ActiveTimerMiniBar(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _compactSelectedIndex,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/');
            case 1:
              context.go('/plan');
            case 2:
              context.go('/trends');
            case 3:
              showMoreSheet(context);
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Log',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'Plan',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: Icon(Icons.show_chart),
            label: 'Trends',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}
