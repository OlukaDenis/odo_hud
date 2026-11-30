import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/bump_version.dart' as bump;

void main() {
  group('AppVersion.parse & bump', () {
    test('parses standard X.Y.Z+N version', () {
      final version = bump.AppVersion.parse('1.0.14+14');
      expect(version.major, 1);
      expect(version.minor, 0);
      expect(version.patch, 14);
      expect(version.build, 14);
      expect(version.toString(), '1.0.14+14');
    });

    test('parses X.Y.Z without build number as build 0', () {
      final version = bump.AppVersion.parse('2.3.4');
      expect(version.build, 0);
      expect(version.bump(bump.BumpType.build).toString(), '2.3.4+1');
    });

    test('bumps build number only', () {
      final v = bump.AppVersion.parse('1.0.14+14');
      expect(v.bump(bump.BumpType.build).toString(), '1.0.14+15');
    });

    test('bumps patch and increments build', () {
      final v = bump.AppVersion.parse('1.0.14+14');
      expect(v.bump(bump.BumpType.patch).toString(), '1.0.15+15');
    });

    test('bumps minor, resets patch, and increments build', () {
      final v = bump.AppVersion.parse('1.0.14+14');
      expect(v.bump(bump.BumpType.minor).toString(), '1.1.0+15');
    });

    test('bumps major, resets minor & patch, and increments build', () {
      final v = bump.AppVersion.parse('1.2.14+14');
      expect(v.bump(bump.BumpType.major).toString(), '2.0.0+15');
    });

    test('throws FormatException on invalid version string', () {
      expect(
        () => bump.AppVersion.parse('invalid'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('computePubspecBump', () {
    test('preserves comments, surrounding content, and CRLF line endings', () {
      const sample =
          'name: odo_hud\r\n'
          '# App version comment\r\n'
          'version: 1.0.14+14 # inline note\r\n'
          'environment:\r\n'
          '  sdk: ^3.13.4\r\n';

      final result = bump.computePubspecBump(sample, bump.BumpType.patch);

      expect(result.previousVersion.toString(), '1.0.14+14');
      expect(result.nextVersion.toString(), '1.0.15+15');
      expect(
        result.updatedContent,
        'name: odo_hud\r\n'
        '# App version comment\r\n'
        'version: 1.0.15+15 # inline note\r\n'
        'environment:\r\n'
        '  sdk: ^3.13.4\r\n',
      );
    });

    test('throws when version line is missing', () {
      expect(
        () => bump.computePubspecBump('name: odo_hud\n', bump.BumpType.patch),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('CLI main with temporary pubspec', () {
    late Directory tempDir;
    late File tempPubspec;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('odo_hud_bump_test_');
      tempPubspec = File('${tempDir.path}${Platform.pathSeparator}pubspec.yaml');
      tempPubspec.writeAsStringSync('name: odo_hud\nversion: 1.0.14+14\n');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('--dry-run does not modify pubspec.yaml', () {
      bump.main(['patch', '--dry-run', '--pubspec', tempPubspec.path]);
      expect(tempPubspec.readAsStringSync(), 'name: odo_hud\nversion: 1.0.14+14\n');
    });

    test('writes bumped version to pubspec.yaml', () {
      bump.main(['minor', '--pubspec', tempPubspec.path]);
      expect(tempPubspec.readAsStringSync(), 'name: odo_hud\nversion: 1.1.0+15\n');
    });
  });
}
