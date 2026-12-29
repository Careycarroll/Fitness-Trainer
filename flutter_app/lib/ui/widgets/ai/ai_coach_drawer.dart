import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/ai_providers.dart';
import '../../../services/ai/ai_models.dart';

/// Responsive slide-over BYOK AI Coach drawer (`#278`).
class AiCoachDrawer extends ConsumerStatefulWidget {
  const AiCoachDrawer({super.key});

  static const List<String> quickPrompts = <String>[
    'Review my last 7 days',
    'Suggest warmup for today',
    'Swap around sore joint',
    'Check volume vs MRV',
  ];

  @override
  ConsumerState<AiCoachDrawer> createState() => _AiCoachDrawerState();
}

class _AiCoachDrawerState extends ConsumerState<AiCoachDrawer> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (overrideText == null) _inputCtrl.clear();
    await ref.read(aiCoachChatProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  Future<void> _inspectContext() async {
    final contextText = ref.read(aiCoachChatProvider.notifier).previewContext();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Context Sent to AI'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(
              contextText,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: contextText));
              Navigator.of(ctx).pop();
            },
            child: const Text('Copy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(byokAiConfigProvider);
    final keyStatus =
        ref.watch(byokKeyStatusProvider).valueOrNull ?? const <AiProviderKind, bool>{};
    final chat = ref.watch(aiCoachChatProvider);
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final drawerWidth = width >= 520 ? 400.0 : width * 0.92;

    final isConfigured = config.provider != AiProviderKind.none &&
        (!config.provider.requiresApiKey || keyStatus[config.provider] == true);

    return Drawer(
      width: drawerWidth,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, color: scheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Coach',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          config.provider == AiProviderKind.none
                              ? 'Not configured (offline)'
                              : '${config.provider.label} · ${config.effectiveModel}',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Inspect Context',
                    icon: const Icon(Icons.visibility_outlined),
                    onPressed: _inspectContext,
                  ),
                  IconButton(
                    tooltip: 'Clear Chat',
                    icon: const Icon(Icons.delete_sweep_outlined),
                    onPressed: chat.messages.isEmpty
                        ? null
                        : () => ref.read(aiCoachChatProvider.notifier).clearChat(),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (!isConfigured)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 40,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Private BYOK AI Coach',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Fitness Trainer works 100% offline with zero accounts. To enable the optional AI Coach, add your own Gemini, OpenAI, Anthropic key or local Ollama server in Settings.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        icon: const Icon(Icons.settings_outlined),
                        label: const Text('Configure in Settings'),
                        onPressed: () {
                          Navigator.of(context).maybePop();
                          context.go('/settings?section=aiCoach');
                        },
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              if (chat.messages.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final prompt in AiCoachDrawer.quickPrompts)
                        ActionChip(
                          label: Text(prompt),
                          onPressed: () => _send(prompt),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: chat.messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Ask about your recent training, joint-safe swaps, warm-ups, or volume landmarks.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.all(12),
                        itemCount: chat.messages.length,
                        itemBuilder: (_, i) {
                          final msg = chat.messages[i];
                          final isUser = msg.role == 'user';
                          return Align(
                            alignment: isUser
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              constraints: BoxConstraints(maxWidth: drawerWidth * 0.85),
                              decoration: BoxDecoration(
                                color: isUser
                                    ? scheme.primaryContainer
                                    : scheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SelectableText(
                                    msg.content,
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  if (!isUser) ...[
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'Copy reply',
                                        icon: const Icon(Icons.copy, size: 15),
                                        onPressed: () {
                                          Clipboard.setData(
                                            ClipboardData(text: msg.content),
                                          );
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('Copied reply.'),
                                              duration: Duration(seconds: 2),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (chat.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: LinearProgressIndicator(),
                ),
              if (chat.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: Text(
                    chat.error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.error),
                  ),
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: CallbackShortcuts(
                        bindings: {
                          const SingleActivator(LogicalKeyboardKey.enter, meta: true):
                              () => _send(),
                          const SingleActivator(LogicalKeyboardKey.enter, control: true):
                              () => _send(),
                        },
                        child: TextField(
                          controller: _inputCtrl,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Ask your coach…',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      tooltip: 'Send',
                      icon: const Icon(Icons.send),
                      onPressed: chat.isLoading ? null : () => _send(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
