import 'package:flutter/material.dart';

const List<String> kBlockFormatOptions = [
  'straight',
  'superset',
  'circuit',
  'emom',
  'amrap',
  'for_time',
  'tabata',
];

class GroupSettingsResult {
  final String? title;
  final String blockType;
  final int? roundsTarget;
  final int? timeCapSec;
  final int? restBetweenRoundsSec;

  const GroupSettingsResult({
    this.title,
    required this.blockType,
    this.roundsTarget,
    this.timeCapSec,
    this.restBetweenRoundsSec,
  });
}

Future<GroupSettingsResult?> showGroupSettingsSheet(
  BuildContext context, {
  String? currentTitle,
  required String currentBlockType,
  int? currentRounds,
  int? currentTimeCapSec,
  int? currentRestSec,
}) {
  return showModalBottomSheet<GroupSettingsResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _GroupSettingsContent(
      currentTitle: currentTitle,
      currentBlockType: currentBlockType,
      currentRounds: currentRounds,
      currentTimeCapSec: currentTimeCapSec,
      currentRestSec: currentRestSec,
    ),
  );
}

class _GroupSettingsContent extends StatefulWidget {
  const _GroupSettingsContent({
    this.currentTitle,
    required this.currentBlockType,
    this.currentRounds,
    this.currentTimeCapSec,
    this.currentRestSec,
  });

  final String? currentTitle;
  final String currentBlockType;
  final int? currentRounds;
  final int? currentTimeCapSec;
  final int? currentRestSec;

  @override
  State<_GroupSettingsContent> createState() => _GroupSettingsContentState();
}

class _GroupSettingsContentState extends State<_GroupSettingsContent> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _roundsCtrl;
  late final TextEditingController _capMinCtrl;
  late final TextEditingController _restCtrl;
  late String _blockType;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.currentTitle ?? '');
    _roundsCtrl = TextEditingController(text: widget.currentRounds?.toString() ?? '');
    _capMinCtrl = TextEditingController(
      text: widget.currentTimeCapSec != null ? (widget.currentTimeCapSec! ~/ 60).toString() : '',
    );
    _restCtrl = TextEditingController(text: widget.currentRestSec?.toString() ?? '');
    _blockType = widget.currentBlockType;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _roundsCtrl.dispose();
    _capMinCtrl.dispose();
    _restCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCond = !const {'straight', 'superset'}.contains(_blockType);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Group Settings',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Group Name (optional)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in kBlockFormatOptions)
                ChoiceChip(
                  label: Text(f.replaceAll('_', ' ').toUpperCase()),
                  selected: _blockType == f,
                  onSelected: (_) => setState(() => _blockType = f),
                ),
            ],
          ),
          if (isCond) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _roundsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Rounds', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _capMinCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cap (min)', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _restCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Rest (sec)', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              final capMin = int.tryParse(_capMinCtrl.text.trim());
              Navigator.of(context).pop(
                GroupSettingsResult(
                  title: _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(),
                  blockType: _blockType,
                  roundsTarget: isCond ? int.tryParse(_roundsCtrl.text.trim()) : null,
                  timeCapSec: (isCond && capMin != null) ? capMin * 60 : null,
                  restBetweenRoundsSec: isCond ? int.tryParse(_restCtrl.text.trim()) : null,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
