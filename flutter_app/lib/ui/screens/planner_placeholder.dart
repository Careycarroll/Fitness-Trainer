import 'package:flutter/material.dart';

class PlannerPlaceholder extends StatelessWidget {
  const PlannerPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Plan')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Planner & Daily WOD generator coming in Phase 2.'),
        ),
      ),
    );
  }
}
