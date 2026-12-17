import 'package:flutter/material.dart';

class SpeciesDetailScreen extends StatelessWidget {
  const SpeciesDetailScreen({super.key, required this.speciesId});

  final String speciesId;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Species Detail')));
  }
}
