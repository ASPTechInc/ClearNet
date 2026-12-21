// SPDX-FileCopyrightText: 2026 ASPTechnologies Incorporation
// SPDX-License-Identifier: MIT

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Project imports:
import 'package:clearnet/shared/utilities/constants.dart';

/// Whether blocking is paused, and when the next pause may start.
class PauseStatus {
  const PauseStatus({this.pausedUntil, this.nextAllowedAt});

  /// When the current pause ends, or null if not paused.
  final DateTime? pausedUntil;

  /// When the next pause may start, or null if one may start now.
  final DateTime? nextAllowedAt;

  bool get isPaused => pausedUntil != null;
  bool get canPause => nextAllowedAt == null;
}

enum PauseResult { paused, cooldown, blockingOff }

/// Talks to the Android side that turns blocking off for
/// [ProtectionPauseController.pauseDuration], at most once every
/// [ProtectionPauseController.cooldown]. Android keeps the times, so blocking
/// comes back on its own even if the app is closed.
class ProtectionPauseController {
  static const platform = MethodChannel(Constants.methodChannelName);

  static const pauseDuration = Duration(
    minutes: Constants.protectionPauseDurationMinutes,
  );
  static const cooldown = Duration(days: Constants.protectionPauseCooldownDays);

  /// The last status read, so every screen shows the same thing.
  static final statusNotifier = ValueNotifier<PauseStatus>(const PauseStatus());

  static Future<PauseStatus> getStatus() async {
    var status = const PauseStatus();
    try {
      final map = await platform.invokeMapMethod<String, dynamic>(
        'getPauseStatus',
      );
      status = PauseStatus(
        pausedUntil: _time(map?['pausedUntil']),
        nextAllowedAt: _time(map?['nextAllowedAt']),
      );
    } on MissingPluginException {
      // Not on Android
    }
    statusNotifier.value = status;
    return status;
  }

  static Future<PauseResult> pause() async {
    final result = await platform.invokeMethod<String>('pauseProtection');
    return switch (result) {
      'PAUSED' => PauseResult.paused,
      'COOLDOWN' => PauseResult.cooldown,
      _ => PauseResult.blockingOff,
    };
  }

  /// Ends a pause early. It still counts towards the cooldown.
  static Future<void> resume() async {
    await platform.invokeMethod('resumeProtection');
  }

  static DateTime? _time(Object? millis) => millis is int && millis > 0
      ? DateTime.fromMillisecondsSinceEpoch(millis)
      : null;
}
