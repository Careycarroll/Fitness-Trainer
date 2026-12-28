import 'package:flutter/material.dart';

class MealsPlaceholder extends StatelessWidget {
  const MealsPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meal Tracker')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Meal tracker coming in Phase 3.'),
        ),
      ),
    );
  }
}
