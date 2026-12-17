import 'package:flutter/material.dart';

class SubmitSightingScreen extends StatelessWidget {
  const SubmitSightingScreen({
    super.key,
    this.initialSpeciesId,
    this.initialImagePath,
  });

  final String? initialSpeciesId;
  final String? initialImagePath;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Submit Sighting')));
  }
}
