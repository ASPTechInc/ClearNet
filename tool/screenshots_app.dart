// SPDX-FileCopyrightText: 2026-2027 ASPTechnologies Incorporation
// SPDX-License-Identifier: MIT

// Opens every screen in turn with example data, for
// scripts/take_screenshots.sh. It is not part of the application.

// Dart imports:
import 'dart:convert';

// Flutter imports:
import 'package:flutter/services.dart';

// Package imports:
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Project imports:
import 'package:clearnet/data/services/app_nav_service.dart';
import 'package:clearnet/data/services/blocklist_manager.dart';
import 'package:clearnet/data/services/theme_service.dart';
import 'package:clearnet/main.dart';
import 'package:clearnet/presentation/navigation/app_routes.dart';
import 'package:clearnet/shared/utilities/constants.dart';

import 'screenshot_helpers.dart';

/// What to do on the Protection tab, by the name of the picture.
final _screens = <String, Future<void> Function()>{
  'protection-screen': () async {},
  'blocked-content-screen': () => tapText('Content'),
  'blocked-apps-screen': () async {
    await tapText('Content');
    await tapText('Applications');
  },
  'settings-screen1': () => tapText('Settings'),
  'settings-screen2': () async {
    await tapText('Settings');
    await scrollToText('Network & DNS');
  },
  'settings-screen3': () async {
    await _openAbout();
    await scrollToText('About');
  },
  'guide-screen': () async {
    await tapText('Settings');
    await tapText('Help & tips');
  },
  'blocked-access-screen': () async {
    // This future ends when the screen closes, so nothing waits for it
    rootNavigator().pushNamed(AppRoutes.blocked).ignore();
    await wait();
  },
  'changelog-dialogue': () async {
    await _openAbout();
    await tapText('Changelog');
  },
  'disable-confirmation-dialogue': () =>
      tapWidget((widget) => widget is Switch, 'the switch'),
  'app-disguise-dialogue': () async {
    await tapText('Settings');
    await tapText('Disguise mode');
  },
  'app-support-dialogue': () async {
    await _openAbout();
    await tapText('Donate');
  },
  'reset-content-dialogue': () async {
    await tapText('Settings');
    await tapText('Reset content');
  },
};

Future<void> _openAbout() async {
  await tapText('Settings');
  await tapText('About');
}

/// Example answers from the Android side, so that no permission is needed and
/// the VPN is never started.
final _answers = <String, Object?>{
  'isAccessibilityServiceEnabled': true,
  'isIgnoringBatteryOptimizations': true,
  'startVpn': null,
  'stopVpn': null,
  'getStats': {
    Constants.blockedWebsitesCountKey: 12,
    Constants.blockedAppsCountKey: 3,
    Constants.weeklyWebsitesCountKey: 64,
    Constants.weeklyAppsCountKey: 11,
    Constants.monthlyWebsitesCountKey: 230,
    Constants.monthlyAppsCountKey: 38,
  },
  'getInstalledApps': [
    for (final (name, package) in [
      ('Bitwarden', 'com.x8bit.bitwarden'),
      ('Brave', 'com.brave.browser'),
      ('Breezy Weather', 'org.breezyweather'),
      ('Fossify Calendar', 'org.fossify.calendar'),
      ('Fossify Gallery', 'org.fossify.gallery'),
      ('Tusky', 'com.keylesspalace.tusky'),
      ('VLC', 'org.videolan.vlc'),
    ])
      {'name': name, 'packageName': package},
  ],
};

/// Gives the [_answers] instead of asking Android.
class _Binding extends WidgetsFlutterBinding {
  @override
  BinaryMessenger createBinaryMessenger() =>
      _Messenger(super.createBinaryMessenger());
}

class _Messenger extends BinaryMessenger {
  const _Messenger(this._android);

  final BinaryMessenger _android;

  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    const codec = StandardMethodCodec();
    if (channel == Constants.methodChannelName) {
      final method = codec.decodeMethodCall(message).method;
      if (_answers.containsKey(method)) {
        return Future.value(codec.encodeSuccessEnvelope(_answers[method]));
      }
    }
    return _android.send(channel, message);
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      _android.setMessageHandler(channel, handler);

  @override
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    PlatformMessageResponseCallback? callback,
  ) async => ServicesBinding.instance.channelBuffers.push(
    channel,
    data,
    callback ?? (_) {},
  );
}

Future<void> main() {
  _Binding();
  return runScreenshots(() async {
    final preferences = SharedPreferencesAsync();
    await preferences.setBool('has_seen_app_tour', true);
    await preferences.setBool('is_blocking_enabled', true);
    await preferences.setStringList(Constants.blockedAppsKey, [
      'com.brave.browser',
      'com.keylesspalace.tusky',
    ]);
    // Names that belong to nobody, instead of real websites
    await BlocklistManager.importFromJson(
      jsonEncode({
        'domains': [
          'adult-site.example',
          'betting.example',
          'casino.example',
          'time-waster.example',
        ],
        'keywords': ['casino', 'betting'],
        'whitelist': ['school.example'],
      }),
    );
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      await ThemeService().updateThemeMode(theme);
      for (final MapEntry(key: name, value: prepare) in _screens.entries) {
        AppNavigationService.controller.jumpToTab(0);
        await open(const ClearNetApp());
        await waitForText('Blocking active');
        // Until the checks at the start are done
        await wait(1500);
        await prepare();
        await takePicture('${theme.name}-theme/$name-${theme.name}');
      }
    }
  });
}
