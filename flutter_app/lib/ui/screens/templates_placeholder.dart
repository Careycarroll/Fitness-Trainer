import 'package:flutter/material.dart';

class TemplatesPlaceholder extends StatelessWidget {
  const TemplatesPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Templates')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Saved workout templates coming in Phase 2.'),
        ),
      ),
    );
  }
}
