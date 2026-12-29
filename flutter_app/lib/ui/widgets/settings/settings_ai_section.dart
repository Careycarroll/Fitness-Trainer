import 'package:flutter/material.dart';

import 'byok_ai_settings_card.dart';
import 'settings_category.dart';

/// Category 4: AI Coach (BYOK) with privacy summary footer.
class SettingsAiSection extends StatelessWidget {
  const SettingsAiSection({
    super.key,
    this.highlightedSectionId,
    this.sectionKeys,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsHighlightWrapper(
          sectionId: 'byok_ai',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: const ByokAiSettingsCard(),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_user_outlined, size: 18, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Local-First Privacy: API keys and Ollama tokens are saved exclusively in the OS Keychain / Android Keystore. They are never written to SQLite, JSON backups, CSV/Markdown exports, or folder sync.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
