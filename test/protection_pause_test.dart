// SPDX-FileCopyrightText: 2026 ASPTechnologies Incorporation
// SPDX-License-Identifier: MIT

// Flutter imports:
import 'package:flutter/services.dart';

// Package imports:
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

// Project imports:
import 'package:clearnet/data/controllers/protection_pause_controller.dart';
import 'package:clearnet/presentation/screens/settings_screen.dart';
import 'package:clearnet/shared/utilities/constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();

  const channel = MethodChannel(Constants.methodChannelName);
  final calls = <String>[];
  Object? pauseArguments;
  var status = <String, int>{'pausedUntil': 0, 'nextAllowedAt': 0};
  var pauseResult = 'PAUSED';

  setUp(() async {
    calls.clear();
    pauseArguments = null;
    status = {'pausedUntil': 0, 'nextAllowedAt': 0};
    pauseResult = 'PAUSED';
    await SharedPreferencesAsync().clear();
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: Constants.appName,
      packageName: 'com.example.clearnet',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          switch (call.method) {
            case 'getPauseStatus':
              return status;
            case 'pauseProtection':
              pauseArguments = call.arguments;
              if (pauseResult == 'PAUSED') {
                final until = DateTime.now()
                    .add(ProtectionPauseController.pauseDuration)
                    .millisecondsSinceEpoch;
                status = {'pausedUntil': until, 'nextAllowedAt': until};
              }
              return pauseResult;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('ProtectionPauseController', () {
    test('zero times mean not paused and free to pause', () async {
      final result = await ProtectionPauseController.getStatus();
      expect(result.isPaused, isFalse);
      expect(result.canPause, isTrue);
    });

    test('reads the pause end and the next allowed time', () async {
      final until = DateTime(2030, 1, 1, 12, 5);
      final next = DateTime(2030, 1, 4, 12);
      status = {
        'pausedUntil': until.millisecondsSinceEpoch,
        'nextAllowedAt': next.millisecondsSinceEpoch,
      };
      final result = await ProtectionPauseController.getStatus();
      expect(result.pausedUntil, until);
      expect(result.nextAllowedAt, next);
      expect(ProtectionPauseController.statusNotifier.value.isPaused, isTrue);
    });

    test('sends the lengths from Constants', () async {
      await ProtectionPauseController.pause();
      expect(pauseArguments, {
        'durationMs': const Duration(
          minutes: Constants.protectionPauseDurationMinutes,
        ).inMilliseconds,
        'cooldownMs': const Duration(
          days: Constants.protectionPauseCooldownDays,
        ).inMilliseconds,
      });
    });

    test('maps the Android results', () async {
      expect(await ProtectionPauseController.pause(), PauseResult.paused);
      pauseResult = 'COOLDOWN';
      expect(await ProtectionPauseController.pause(), PauseResult.cooldown);
      pauseResult = 'BLOCKING_OFF';
      expect(await ProtectionPauseController.pause(), PauseResult.blockingOff);
    });
  });

  group('Pause tile in Settings', () {
    Finder tile() =>
        find.widgetWithText(ListTile, 'Pause protection for 5 minutes');

    Future<void> showSettings(
      WidgetTester tester, {
      bool blocking = true,
    }) async {
      await SharedPreferencesAsync().setBool('is_blocking_enabled', blocking);
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await tester.pumpAndSettle();
      // The tile is below the top of the list, so bring it fully on screen
      await tester.ensureVisible(tile());
      await tester.pumpAndSettle();
    }

    testWidgets('is off while blocking is off', (tester) async {
      await showSettings(tester, blocking: false);
      expect(tester.widget<ListTile>(tile()).enabled, isFalse);
      expect(find.text('Blocking is off'), findsOneWidget);
    });

    testWidgets('is off during the cooldown', (tester) async {
      status = {
        'pausedUntil': 0,
        'nextAllowedAt': DateTime.now()
            .add(const Duration(days: 2))
            .millisecondsSinceEpoch,
      };
      await showSettings(tester);
      expect(tester.widget<ListTile>(tile()).enabled, isFalse);
      expect(find.textContaining('Available again'), findsOneWidget);
    });

    testWidgets('cancelling the dialogue does not pause', (tester) async {
      await showSettings(tester);
      await tester.tap(tile());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, isNot(contains('pauseProtection')));
    });

    testWidgets('confirming pauses, and tapping again resumes', (tester) async {
      await showSettings(tester);
      await tester.tap(tile());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pause for 5 minutes'));
      await tester.pumpAndSettle();

      expect(calls, contains('pauseProtection'));
      final paused = find.widgetWithText(ListTile, 'Protection paused');
      expect(paused, findsOneWidget);

      status = {'pausedUntil': 0, 'nextAllowedAt': status['nextAllowedAt']!};
      await tester.tap(paused);
      await tester.pumpAndSettle();
      expect(calls, contains('resumeProtection'));
      expect(find.textContaining('Available again'), findsOneWidget);

      // Let the timer that reloads when the pause ends go
      await tester.pumpWidget(const SizedBox());
    });
  });
}
