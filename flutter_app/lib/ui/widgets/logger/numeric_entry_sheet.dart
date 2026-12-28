import 'package:flutter/material.dart';

Future<double?> showNumericEntrySheet(
  BuildContext context, {
  required String title,
  required String initialValue,
  bool allowDecimal = true,
  String? suffix,
}) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _NumericEntryContent(
      title: title,
      initialValue: initialValue,
      allowDecimal: allowDecimal,
      suffix: suffix,
    ),
  );
}

class _NumericEntryContent extends StatefulWidget {
  const _NumericEntryContent({
    required this.title,
    required this.initialValue,
    required this.allowDecimal,
    this.suffix,
  });

  final String title;
  final String initialValue;
  final bool allowDecimal;
  final String? suffix;

  @override
  State<_NumericEntryContent> createState() => _NumericEntryContentState();
}

class _NumericEntryContentState extends State<_NumericEntryContent> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
    _ctrl.selection = TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_ctrl.text.trim());
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(decimal: widget.allowDecimal),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              suffixText: widget.suffix,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _submit,
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
