import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'device_classification.dart';
import 'orientation_policy.dart';

class OrientationManager extends StatefulWidget {
  const OrientationManager({required this.child, super.key});

  final Widget child;

  @override
  State<OrientationManager> createState() => _OrientationManagerState();
}

class _OrientationManagerState extends State<OrientationManager>
    with WidgetsBindingObserver {
  OrientationEligibility? _lastAppliedEligibility;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _applyPolicyForCurrentDisplay();
  }

  @override
  void didChangeMetrics() {
    _applyPolicyForCurrentDisplay();
  }

  void _applyPolicyForCurrentDisplay() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    final display = View.of(context).display;
    final eligibility = DeviceClassifier.orientationEligibility(
      displaySize: display.size,
      devicePixelRatio: display.devicePixelRatio,
    );
    if (eligibility == _lastAppliedEligibility) return;

    _lastAppliedEligibility = eligibility;
    unawaited(
      SystemChrome.setPreferredOrientations(
        OrientationPolicy.forEligibility(eligibility),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
