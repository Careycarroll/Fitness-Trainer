import 'package:flutter/material.dart';

class TrendsPlaceholder extends StatelessWidget {
  const TrendsPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trends')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Volume, PR, and e1RM trends coming in Phase 3.'),
        ),
      ),
    );
  }
}
