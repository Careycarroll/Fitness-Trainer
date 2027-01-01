import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../engine/reminder_schedule.dart';
import '../../providers/ai_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/sync_provider.dart';
import '../../services/ai/ai_models.dart';
import '../theme/app_theme.dart';
import '../theme/layout_breakpoints.dart';
import '../widgets/settings/my_profile_header_card.dart';
import '../widgets/settings/settings_ai_section.dart';
import '../widgets/settings/settings_appearance_section.dart';
import '../widgets/settings/settings_category.dart';
import '../widgets/settings/settings_coaching_section.dart';
import '../widgets/settings/settings_data_tab.dart';
import '../widgets/settings/settings_notifications_section.dart';
import '../widgets/settings/settings_profiles_tab.dart';
import '../widgets/settings/settings_search_index.dart';
import '../widgets/settings/settings_training_section.dart';
import '../widgets/settings/setup_checklist_card.dart';

enum PreferencesHubMode { profile, settings }

/// My Profile screen: athlete summary, Gyms & Equipment, Training & Logger,
/// and Coaching, 1RMs & Landmarks.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.initialCategory,
    this.initialSectionId,
  });

  final SettingsCategory? initialCategory;
  final String? initialSectionId;

  @override
  Widget build(BuildContext context) {
    return _PreferencesHubScreen(
      mode: PreferencesHubMode.profile,
      initialCategory: initialCategory,
      initialSectionId: initialSectionId,
    );
  }
}

/// App Settings screen: Setup Guide, Notifications/Timers/Haptics, AI Coach,
/// Appearance & Accessibility, and Data, Sync & Security.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.initialCategory,
    this.initialSectionId,
  });

  final SettingsCategory? initialCategory;
  final String? initialSectionId;

  @override
  Widget build(BuildContext context) {
    return _PreferencesHubScreen(
      mode: PreferencesHubMode.settings,
      initialCategory: initialCategory,
      initialSectionId: initialSectionId,
    );
  }
}

class _PreferencesHubScreen extends ConsumerStatefulWidget {
  const _PreferencesHubScreen({
    required this.mode,
    this.initialCategory,
    this.initialSectionId,
  });

  final PreferencesHubMode mode;
  final SettingsCategory? initialCategory;
  final String? initialSectionId;

  @override
  ConsumerState<_PreferencesHubScreen> createState() =>
      _PreferencesHubScreenState();
}

class _PreferencesHubScreenState extends ConsumerState<_PreferencesHubScreen> {
  List<SettingsCategory> get _categories =>
      widget.mode == PreferencesHubMode.profile
          ? SettingsCategory.profileCategories
          : SettingsCategory.appSettingsCategories;

  String get _hubTitle =>
      widget.mode == PreferencesHubMode.profile ? 'My Profile' : 'Settings';

  String get _searchHint => widget.mode == PreferencesHubMode.profile
      ? 'Search profile & settings…'
      : 'Search settings & profile…';

  SettingsCategory _resolveCategory(SettingsCategory? requested) {
    if (requested != null && _categories.contains(requested)) {
      return requested;
    }
    return _categories.first;
  }

  late SettingsCategory _selectedCategory =
      _resolveCategory(widget.initialCategory);
  final _searchCtrl = TextEditingController();
  final _detailScrollCtrl = ScrollController();
  final Map<String, GlobalKey> _sectionKeys = {};
  String _searchQuery = '';
  String? _highlightedSectionId;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    final sec = widget.initialSectionId;
    if (sec != null && sec.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerHighlight(sec);
      });
    }
  }

  @override
  void didUpdateWidget(covariant _PreferencesHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != null &&
        widget.initialCategory != oldWidget.initialCategory &&
        _categories.contains(widget.initialCategory)) {
      setState(() => _selectedCategory = widget.initialCategory!);
    }
    if (widget.initialSectionId != null &&
        widget.initialSectionId != oldWidget.initialSectionId &&
        widget.initialSectionId!.isNotEmpty) {
      _triggerHighlight(widget.initialSectionId!);
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _searchCtrl.dispose();
    _detailScrollCtrl.dispose();
    super.dispose();
  }

  void _triggerHighlight(String sectionId) {
    _highlightTimer?.cancel();
    setState(() => _highlightedSectionId = sectionId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _sectionKeys[sectionId]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 260),
          alignment: 0.1,
          curve: Curves.easeOutCubic,
        );
      }
    });
    _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _highlightedSectionId = null);
    });
  }

  void _navigateToCategorySection(
    SettingsCategory category,
    String sectionId, {
    required bool isWide,
  }) {
    final belongsHere = _categories.contains(category);
    if (!belongsHere) {
      final router = GoRouter.maybeOf(context);
      final base = category.isProfileCategory ? '/profile' : '/settings';
      if (router != null) {
        router.go('$base?section=${category.queryValue}&highlight=$sectionId');
      } else {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _SettingsCategoryDetailPage(
              category: category,
              initialHighlightSectionId: sectionId,
            ),
          ),
        );
      }
      return;
    }

    setState(() => _selectedCategory = category);
    if (isWide) {
      if (_detailScrollCtrl.hasClients) {
        _detailScrollCtrl.jumpTo(0);
      }
      _triggerHighlight(sectionId);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _SettingsCategoryDetailPage(
            category: category,
            initialHighlightSectionId: sectionId,
          ),
        ),
      );
    }
  }

  void _onSearchResultSelected(
    SettingsSearchEntry entry, {
    required bool isWide,
  }) {
    _searchCtrl.clear();
    setState(() => _searchQuery = '');
    _navigateToCategorySection(entry.category, entry.id, isWide: isWide);
  }

  void _openCategoryOnPhone(SettingsCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SettingsCategoryDetailPage(category: category),
      ),
    );
  }

  Map<SettingsCategory, String> _buildLiveSubtitles() {
    final activeProfile = ref.watch(activeProfileProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final maxesCount = ref.watch(knownMaxesProvider).length;
    final aiConfig = ref.watch(byokAiConfigProvider);
    final keyStatus =
        ref.watch(byokKeyStatusProvider).valueOrNull ??
            const <AiProviderKind, bool>{};
    final sync = ref.watch(syncProvider);

    var equipCount = 0;
    if (activeProfile != null) {
      try {
        equipCount =
            (jsonDecode(activeProfile.availableJson) as List<dynamic>).length;
      } catch (_) {}
    }
    final gymsSubtitle = activeProfile != null
        ? '${activeProfile.name} · $equipCount items'
        : 'Manage profiles & equipment';

    final trainingSubtitle =
        '${prefs.weightUnit} · ${prefs.distanceUnit} · RIR ${prefs.defaultRir.toStringAsFixed(1)}';

    final notifParts = <String>[
      if (prefs.workoutRemindersEnabled)
        'Workout ${ReminderSchedulePlanner.formatTimeLabel(prefs.preferredWorkoutHour, prefs.preferredWorkoutMinute)}'
      else
        'Reminders Off',
      if (prefs.mealRemindersEnabled) 'Meals On',
      '${prefs.defaultRestSec}s rest',
      'Haptics ${prefs.hapticsEnabled ? 'On' : 'Off'}',
    ];
    final notificationsSubtitle = notifParts.join(' · ');

    final coachingSubtitle =
        '$maxesCount 1RM${maxesCount == 1 ? '' : 's'} · Readiness ${prefs.promptReadinessOnStart ? 'On' : 'Off'}';

    final String aiSubtitle;
    if (aiConfig.provider == AiProviderKind.none) {
      aiSubtitle = 'Off · Local only';
    } else if (aiConfig.provider == AiProviderKind.ollama) {
      aiSubtitle = 'Ollama · ${aiConfig.effectiveModel}';
    } else {
      final hasKey = keyStatus[aiConfig.provider] == true;
      aiSubtitle =
          '${aiConfig.provider.label} · ${hasKey ? 'Key stored' : 'Needs key'}';
    }

    final paletteLabel = prefs.themeMode == AppThemeMode.light
        ? prefs.lightTheme.label
        : prefs.colorTheme.label;
    final appearanceSubtitle =
        '${prefs.themeMode.label} · $paletteLabel · ${(prefs.uiScale * 100).round()}%';

    final dataSyncSubtitle =
        'App Lock ${prefs.appLockEnabled ? 'On' : 'Off'} · Auto-Sync ${sync.enabled ? 'On' : 'Off'}';

    return {
      SettingsCategory.gyms: gymsSubtitle,
      SettingsCategory.training: trainingSubtitle,
      SettingsCategory.notifications: notificationsSubtitle,
      SettingsCategory.coaching: coachingSubtitle,
      SettingsCategory.aiCoach: aiSubtitle,
      SettingsCategory.appearance: appearanceSubtitle,
      SettingsCategory.dataSync: dataSyncSubtitle,
    };
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchCtrl,
      decoration: InputDecoration(
        hintText: _searchHint,
        prefixIcon: const Icon(Icons.search, size: 20),
        isDense: true,
        border: const OutlineInputBorder(),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.clear, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                },
              ),
      ),
      onChanged: (v) => setState(() => _searchQuery = v),
    );
  }

  Widget _buildSearchResultsList(
    List<SettingsSearchEntry> results, {
    required bool isWide,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (results.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Column(
          children: [
            Icon(Icons.search_off, size: 32, color: scheme.onSurfaceVariant),
            const SizedBox(height: 8),
            Text(
              'No settings match "$_searchQuery"',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < results.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: isWide,
              leading: Icon(
                results[i].category.icon,
                size: 20,
                color: scheme.primary,
              ),
              title: Text(
                results[i].title,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${results[i].category.isProfileCategory ? 'My Profile' : 'Settings'} · ${results[i].category.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              trailing: isWide ? null : const Icon(Icons.chevron_right, size: 18),
              onTap: () => _onSearchResultSelected(results[i], isWide: isWide),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subtitles = _buildLiveSubtitles();
    final searchResults = searchSettings(_searchQuery);
    final isSearching = _searchQuery.trim().isNotEmpty;
    final layout = LayoutBreakpoints.of(context);
    final isShortLandscape = layout == AppLayoutClass.shortLandscape;
    final layoutIsWide = layout != AppLayoutClass.portrait;
    final scheme = Theme.of(context).colorScheme;
    final checklistDismissed = ref.watch(
      appPreferencesProvider.select((p) => p.setupChecklistDismissed),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final minMasterDetailWidth = isShortLandscape ? 540.0 : 620.0;
        final isWide =
            layoutIsWide && constraints.maxWidth >= minMasterDetailWidth;

        if (isWide) {
          return Scaffold(
            appBar: AppBar(
              toolbarHeight: LayoutBreakpoints.appBarHeight(context),
              title: Text(_hubTitle),
            ),
            body: SafeArea(
              top: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: isShortLandscape ? 220 : 280,
                    child: ListView(
                      padding: EdgeInsets.all(isShortLandscape ? 8 : 12),
                      children: [
                        _buildSearchField(),
                        SizedBox(height: isShortLandscape ? 8 : 12),
                        if (widget.mode == PreferencesHubMode.profile) ...[
                          const MyProfileHeaderCard(compact: true),
                          SizedBox(height: isShortLandscape ? 8 : 12),
                        ] else if (!checklistDismissed) ...[
                          SetupChecklistCard(
                            compact: true,
                            onNavigateToSection: (cat, sec) =>
                                _navigateToCategorySection(
                              cat,
                              sec,
                              isWide: true,
                            ),
                          ),
                          SizedBox(height: isShortLandscape ? 8 : 12),
                        ],
                        if (isSearching)
                          _buildSearchResultsList(searchResults, isWide: true)
                        else
                          for (final cat in _categories)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Material(
                                color: _selectedCategory == cat
                                    ? scheme.primaryContainer
                                        .withValues(alpha: 0.55)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                child: ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  dense: true,
                                  selected: _selectedCategory == cat,
                                  leading: Icon(
                                    cat.icon,
                                    size: 20,
                                    color: _selectedCategory == cat
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                  title: Text(
                                    cat.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontWeight: _selectedCategory == cat
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                  ),
                                  subtitle: isShortLandscape
                                      ? null
                                      : Text(
                                          subtitles[cat] ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                  onTap: () {
                                    setState(() {
                                      _selectedCategory = cat;
                                      _highlightedSectionId = null;
                                    });
                                    if (_detailScrollCtrl.hasClients) {
                                      _detailScrollCtrl.jumpTo(0);
                                    }
                                  },
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 820),
                        child: ListView(
                          controller: _detailScrollCtrl,
                          padding: EdgeInsets.all(isShortLandscape ? 12 : 20),
                          children: [
                            SettingsDetailHeader(category: _selectedCategory),
                            _buildCategoryBody(
                              _selectedCategory,
                              highlightedSectionId: _highlightedSectionId,
                              sectionKeys: _sectionKeys,
                              onNavigateToSection: (cat, sec) =>
                                  _navigateToCategorySection(
                                cat,
                                sec,
                                isWide: true,
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Compact Phone Hub
        return Scaffold(
          appBar: AppBar(title: Text(_hubTitle)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildSearchField(),
              const SizedBox(height: 12),
              if (isSearching)
                _buildSearchResultsList(searchResults, isWide: false)
              else ...[
                if (widget.mode == PreferencesHubMode.profile) ...[
                  const MyProfileHeaderCard(),
                  const SizedBox(height: 14),
                ] else if (!checklistDismissed) ...[
                  SetupChecklistCard(
                    onNavigateToSection: (cat, sec) =>
                        _navigateToCategorySection(cat, sec, isWide: false),
                  ),
                  const SizedBox(height: 14),
                ],
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < _categories.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        () {
                          final cat = _categories[i];
                          return ListTile(
                            leading: Icon(cat.icon, color: scheme.primary),
                            title: Text(
                              cat.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              subtitles[cat] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _openCategoryOnPhone(cat),
                          );
                        }(),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

Widget _buildCategoryBody(
  SettingsCategory category, {
  String? highlightedSectionId,
  Map<String, GlobalKey>? sectionKeys,
  SetupNavigateCallback? onNavigateToSection,
}) {
  return switch (category) {
    SettingsCategory.gyms => SettingsProfilesTab(
        highlightedSectionId: highlightedSectionId,
        sectionKeys: sectionKeys,
      ),
    SettingsCategory.training => SettingsTrainingSection(
        highlightedSectionId: highlightedSectionId,
        sectionKeys: sectionKeys,
      ),
    SettingsCategory.notifications => SettingsNotificationsSection(
        highlightedSectionId: highlightedSectionId,
        sectionKeys: sectionKeys,
      ),
    SettingsCategory.coaching => SettingsCoachingSection(
        highlightedSectionId: highlightedSectionId,
        sectionKeys: sectionKeys,
      ),
    SettingsCategory.aiCoach => SettingsAiSection(
        highlightedSectionId: highlightedSectionId,
        sectionKeys: sectionKeys,
      ),
    SettingsCategory.appearance => SettingsAppearanceSection(
        highlightedSectionId: highlightedSectionId,
        sectionKeys: sectionKeys,
      ),
    SettingsCategory.dataSync => SettingsDataSection(
        highlightedSectionId: highlightedSectionId,
        sectionKeys: sectionKeys,
        onNavigateToSection: onNavigateToSection,
      ),
  };
}

class _SettingsCategoryDetailPage extends StatefulWidget {
  const _SettingsCategoryDetailPage({
    required this.category,
    this.initialHighlightSectionId,
  });

  final SettingsCategory category;
  final String? initialHighlightSectionId;

  @override
  State<_SettingsCategoryDetailPage> createState() =>
      _SettingsCategoryDetailPageState();
}

class _SettingsCategoryDetailPageState
    extends State<_SettingsCategoryDetailPage> {
  final Map<String, GlobalKey> _sectionKeys = {};
  String? _highlightedSectionId;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    final id = widget.initialHighlightSectionId;
    if (id != null) {
      _highlightedSectionId = id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _sectionKeys[id]?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 260),
            alignment: 0.1,
            curve: Curves.easeOutCubic,
          );
        }
      });
      _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => _highlightedSectionId = null);
      });
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  void _navigateFromDetail(SettingsCategory category, String sectionId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      Navigator.of(context).pop();
      final base = category.isProfileCategory ? '/profile' : '/settings';
      router.go('$base?section=${category.queryValue}&highlight=$sectionId');
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _SettingsCategoryDetailPage(
            category: category,
            initialHighlightSectionId: sectionId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.category.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildCategoryBody(
            widget.category,
            highlightedSectionId: _highlightedSectionId,
            sectionKeys: _sectionKeys,
            onNavigateToSection: _navigateFromDetail,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
