import 'package:flutter/material.dart';

import '../widgets/settings/settings_preferences_tab.dart';
import '../widgets/settings/settings_profiles_tab.dart';
import '../widgets/settings/settings_training_tab.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Settings'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Gym & Equip'),
              Tab(text: 'Defaults & 1RM'),
              Tab(text: 'Preferences'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            SettingsProfilesTab(),
            SettingsTrainingTab(),
            SettingsPreferencesTab(),
          ],
        ),
      ),
    );
  }
}
