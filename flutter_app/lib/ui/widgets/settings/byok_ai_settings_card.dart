import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/ai_providers.dart';
import '../../../providers/security_providers.dart';
import '../../../services/ai/ai_models.dart';

/// Settings card for optional BYOK AI configuration (`#278`).
///
/// API keys and Ollama bearer tokens are stored strictly in [SecureSecretStore]
/// (OS Keychain / Android Keystore) and never written to Drift SQLite.
class ByokAiSettingsCard extends ConsumerStatefulWidget {
  const ByokAiSettingsCard({super.key});

  @override
  ConsumerState<ByokAiSettingsCard> createState() => _ByokAiSettingsCardState();
}

class _ByokAiSettingsCardState extends ConsumerState<ByokAiSettingsCard> {
  final _keyCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _ollamaUrlCtrl = TextEditingController();
  String? _lastLoadedProviderId;
  bool _testing = false;
  String? _testMessage;
  bool _testIsError = false;
  bool _savingKey = false;

  @override
  void dispose() {
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    _ollamaUrlCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(ByokAiConfig config) {
    if (_lastLoadedProviderId != config.provider.id) {
      _lastLoadedProviderId = config.provider.id;
      _modelCtrl.text = config.effectiveModel;
      _ollamaUrlCtrl.text = config.ollamaBaseUrl;
      _keyCtrl.clear();
      _testMessage = null;
    } else if (_ollamaUrlCtrl.text.isEmpty && config.ollamaBaseUrl.isNotEmpty) {
      _ollamaUrlCtrl.text = config.ollamaBaseUrl;
    }
  }

  Future<void> _saveKey(AiProviderKind provider) async {
    final secretKey = provider.secretKey;
    final raw = _keyCtrl.text.trim();
    if (secretKey == null || raw.isEmpty) return;
    setState(() => _savingKey = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(secureSecretStoreProvider).write(secretKey, raw);
      _keyCtrl.clear();
      ref.invalidate(byokKeyStatusProvider);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('${provider.label} credential saved to OS Keychain.')),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not save key: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingKey = false);
    }
  }

  Future<void> _clearKey(AiProviderKind provider) async {
    final secretKey = provider.secretKey;
    if (secretKey == null) return;
    setState(() => _savingKey = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(secureSecretStoreProvider).delete(secretKey);
      ref.invalidate(byokKeyStatusProvider);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('${provider.label} credential removed from OS Keychain.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingKey = false);
    }
  }

  Future<void> _testConnection(ByokAiConfig config) async {
    setState(() {
      _testing = true;
      _testMessage = null;
      _testIsError = false;
    });
    try {
      final msg = await ref.read(aiClientProvider).testConnection(config);
      if (!mounted) return;
      setState(() {
        _testMessage = msg;
        _testIsError = false;
      });
    } on AiClientException catch (e) {
      if (!mounted) return;
      setState(() {
        _testMessage = e.message;
        _testIsError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testMessage = e.toString();
        _testIsError = true;
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(byokAiConfigProvider);
    final notifier = ref.read(byokAiConfigProvider.notifier);
    final keyStatus =
        ref.watch(byokKeyStatusProvider).valueOrNull ?? const <AiProviderKind, bool>{};
    final scheme = Theme.of(context).colorScheme;
    _syncControllers(config);

    final hasKey = keyStatus[config.provider] == true;
    final active = config.provider != AiProviderKind.none;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_outlined, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'BYOK AI Coach (Optional)',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (active && hasKey)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3FB950).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF3FB950).withValues(alpha: 0.5),
                      ),
                    ),
                    child: const Text(
                      'Stored in OS Keychain',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF3FB950),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '100% optional. Bring your own API key or connect to a local Ollama server. Keys stay exclusively in the OS keychain and are excluded from backups & sync.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final kind in AiProviderKind.values)
                  ChoiceChip(
                    label: Text(kind.label),
                    selected: config.provider == kind,
                    onSelected: (_) => notifier.setProvider(kind),
                  ),
              ],
            ),
            if (active) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _keyCtrl,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: config.provider == AiProviderKind.ollama
                      ? 'Ollama Bearer Token (optional)'
                      : '${config.provider.label} API Key',
                  hintText: hasKey ? 'Saved — enter new value to replace' : 'Paste key here',
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.key, size: 18),
                    label: const Text('Save to Keychain'),
                    onPressed: _savingKey ? null : () => _saveKey(config.provider),
                  ),
                  if (hasKey)
                    TextButton.icon(
                      icon: Icon(Icons.delete_outline, size: 18, color: scheme.error),
                      label: Text('Clear Key', style: TextStyle(color: scheme.error)),
                      onPressed: _savingKey ? null : () => _clearKey(config.provider),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _modelCtrl,
                decoration: InputDecoration(
                  labelText: 'Model',
                  hintText: config.provider.defaultModel,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => notifier.update(config.copyWith(model: v.trim())),
              ),
              if (config.provider.presetModels.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in config.provider.presetModels)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(preset),
                        onPressed: () {
                          _modelCtrl.text = preset;
                          notifier.update(config.copyWith(model: preset));
                        },
                      ),
                  ],
                ),
              ],
              if (config.provider == AiProviderKind.ollama) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _ollamaUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ollama Base URL',
                    hintText: 'http://localhost:11434',
                    helperText:
                        'Use localhost on macOS, 10.0.2.2 (emulator), or your LAN host (port 11434). HTTPS required for public hosts.',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => notifier.update(
                    config.copyWith(ollamaBaseUrl: v.trim()),
                  ),
                ),
              ],
              const Divider(height: 24),
              Text(
                'Shared Context (Privacy Toggles)',
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Workouts & PRs'),
                subtitle: const Text('Share last 14 days of sessions and 7d muscle volume'),
                value: config.includeWorkoutsContext,
                onChanged: (v) =>
                    notifier.update(config.copyWith(includeWorkoutsContext: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Nutrition & Macros'),
                subtitle: const Text('Share 7d average calories, protein & adaptive TDEE'),
                value: config.includeNutritionContext,
                onChanged: (v) =>
                    notifier.update(config.copyWith(includeNutritionContext: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Joint Avoids & Equipment'),
                subtitle: const Text('Share active gym equipment and injury/twinge flags'),
                value: config.includeInjuriesContext,
                onChanged: (v) =>
                    notifier.update(config.copyWith(includeInjuriesContext: v)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: _testing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check, size: 18),
                label: const Text('Test Connection'),
                onPressed: _testing ? null : () => _testConnection(config),
              ),
              if (_testMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _testMessage!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _testIsError
                            ? scheme.error
                            : const Color(0xFF3FB950),
                      ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
