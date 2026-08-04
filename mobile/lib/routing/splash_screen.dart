import 'package:flutter/material.dart';

/// Shown only while AuthController's initial build() resolves (reading
/// secure storage to check for an existing session) - typically a few
/// milliseconds, but real disk/keystore I/O nonetheless, so a blocking
/// splash beats a flash of the wrong screen.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
