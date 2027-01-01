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
    if (location.startsWith('/plan')) return 0;
    if (location.startsWith('/trends')) return 1;
    if (location.startsWith('/meals')) return 3;
    if (location.startsWith('/profile') ||
        location.startsWith('/settings') ||
        location.startsWith('/catalog') ||
        location.startsWith('/templates')) {
      return 4;
    }
    return 2;
  }

  int get _railSelectedIndex {
    if (location.startsWith('/plan')) return 1;
    if (location.startsWith('/trends')) return 2;
    if (location.startsWith('/catalog')) return 3;
    if (location.startsWith('/templates')) return 4;
    if (location.startsWith('/meals')) return 5;
    if (location.startsWith('/profile')) return 6;
    if (location.startsWith('/settings')) return 7;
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
              context.go('/profile');
            case 7:
              context.go('/settings');
          }
        },
        destinations: [
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Home (${mod}1)',
              child: const Icon(Icons.home_outlined),
            ),
            selectedIcon: const Icon(Icons.home),
            label: const Text('Home'),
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
              message: 'My Profile (${mod}7)',
              child: const Icon(Icons.person_outline),
            ),
            selectedIcon: const Icon(Icons.person),
            label: const Text('Profile'),
          ),
          NavigationRailDestination(
            padding: isShortLandscape ? EdgeInsets.zero : null,
            icon: Tooltip(
              message: 'Settings (${mod}8)',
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
      bottomNavigationBar: _PhoneBottomNavBar(
        selectedIndex: _compactSelectedIndex,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/plan');
            case 1:
              context.go('/trends');
            case 2:
              context.go('/');
            case 3:
              context.go('/meals');
            case 4:
              showMoreSheet(context);
          }
        },
      ),
    );
  }
}

class _PhoneBottomNavBar extends StatelessWidget {
  const _PhoneBottomNavBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return Material(
      color: scheme.surfaceContainer,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SideNavItem(
                    label: 'Plan',
                    icon: Icons.event_note_outlined,
                    selectedIcon: Icons.event_note,
                    selected: selectedIndex == 0,
                    onTap: () => onDestinationSelected(0),
                  ),
                ),
                Expanded(
                  child: _SideNavItem(
                    label: 'Trends',
                    icon: Icons.show_chart_outlined,
                    selectedIcon: Icons.show_chart,
                    selected: selectedIndex == 1,
                    onTap: () => onDestinationSelected(1),
                  ),
                ),
                Expanded(
                  child: _CenterHomeNavItem(
                    selected: selectedIndex == 2,
                    ringColor: scaffoldBg,
                    onTap: () => onDestinationSelected(2),
                  ),
                ),
                Expanded(
                  child: _SideNavItem(
                    label: 'Meals',
                    icon: Icons.restaurant_outlined,
                    selectedIcon: Icons.restaurant,
                    selected: selectedIndex == 3,
                    onTap: () => onDestinationSelected(3),
                  ),
                ),
                Expanded(
                  child: _SideNavItem(
                    label: 'More',
                    icon: Icons.more_horiz,
                    selectedIcon: Icons.more_horiz,
                    selected: selectedIndex == 4,
                    onTap: () => onDestinationSelected(4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.primary : scheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 44,
              height: 28,
              decoration: BoxDecoration(
                color: selected
                    ? scheme.primaryContainer.withValues(alpha: 0.75)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                selected ? selectedIcon : icon,
                size: 21,
                color: selected ? scheme.onPrimaryContainer : fg,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterHomeNavItem extends StatelessWidget {
  const _CenterHomeNavItem({
    required this.selected,
    required this.ringColor,
    required this.onTap,
  });

  final bool selected;
  final Color ringColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Home',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              top: -12,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ringColor,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? scheme.primary
                        : scheme.primaryContainer,
                    border: selected
                        ? null
                        : Border.all(
                            color: scheme.primary.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: selected
                            ? scheme.primary.withValues(alpha: 0.35)
                            : Colors.black.withValues(alpha: 0.18),
                        blurRadius: selected ? 12 : 6,
                        offset: Offset(0, selected ? 4 : 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    selected ? Icons.home_rounded : Icons.home_outlined,
                    size: selected ? 26 : 24,
                    color: selected
                        ? scheme.onPrimary
                        : scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                'Home',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

