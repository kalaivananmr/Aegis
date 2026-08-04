import 'package:flutter/material.dart';

/// Placeholder - Module 2 (Vault) UI (document capture, OCR review,
/// step-up re-auth gate) is built after Finance, per docs/07-ui-screens.md
/// and the step-up-gated API already built in ../backend.
class VaultScreen extends StatelessWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vault')),
      body: const Center(child: Text('Coming next: secure document storage.')),
    );
  }
}
