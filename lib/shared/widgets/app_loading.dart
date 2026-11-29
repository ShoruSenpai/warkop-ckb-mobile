import 'package:flutter/material.dart';

class AppLoading extends StatelessWidget {
  const AppLoading({this.label = 'Memuat', super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      liveRegion: true,
      child: const Center(child: CircularProgressIndicator()),
    );
  }
}
