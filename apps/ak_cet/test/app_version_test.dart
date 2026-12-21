import 'dart:io';

import 'package:ak_cet/app/app_version.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app version is single-sourced across pubspec, AppVersion and core', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final RegExpMatch? match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml must declare version: x.y.z+n');

    expect(AppVersion.semver, match!.group(1));
    expect(AppVersion.buildNumber, int.parse(match.group(2)!));
    expect(ExamProfile.defaultAppVersion, AppVersion.semver);
    expect(AppVersion.label, 'v${match.group(1)}');
  });
}
