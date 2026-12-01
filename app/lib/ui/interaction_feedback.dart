import 'package:flutter/services.dart';

/// Device feedback is best effort and never determines whether a save succeeds.
Future<void> touchFeedback({required bool enabled, bool saved = false}) async {
  if (!enabled) return;
  try {
    if (saved) {
      await HapticFeedback.lightImpact();
    } else {
      await HapticFeedback.selectionClick();
    }
  } on PlatformException {
    // Some devices do not expose haptics.
  } on MissingPluginException {
    // Unsupported platforms still retain the visual feedback.
  }
}
