import 'dart:io';

/// Supported semantic + build version bump types.
enum BumpType {
  major,
  minor,
  patch,
  build;

  static BumpType parse(String value) {
    return BumpType.values.firstWhere(
      (type) => type.name == value.toLowerCase(),
      orElse: () => throw FormatException(
        'Invalid bump type "$value". Expected one of: major, minor, patch, build.',
      ),
    );
  }
}

/// Parsed Flutter pubspec version (`<major>.<minor>.<patch>+<build>`).
class AppVersion {
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    required this.build,
  });

  final int major;
  final int minor;
  final int patch;
  final int build;

  static final RegExp _versionPattern = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$',
  );

  static AppVersion parse(String raw) {
    final match = _versionPattern.firstMatch(raw.trim());
    if (match == null) {
      throw FormatException(
        'Invalid pubspec version "$raw". Expected format X.Y.Z or X.Y.Z+N.',
      );
    }
    return AppVersion(
      major: int.parse(match.group(1)!),
      minor: int.parse(match.group(2)!),
      patch: int.parse(match.group(3)!),
      build: match.group(4) != null ? int.parse(match.group(4)!) : 0,
    );
  }

  AppVersion bump(BumpType type) {
    final nextBuild = build + 1;
    switch (type) {
      case BumpType.major:
        return AppVersion(major: major + 1, minor: 0, patch: 0, build: nextBuild);
      case BumpType.minor:
        return AppVersion(major: major, minor: minor + 1, patch: 0, build: nextBuild);
      case BumpType.patch:
        return AppVersion(major: major, minor: minor, patch: patch + 1, build: nextBuild);
      case BumpType.build:
        return AppVersion(major: major, minor: minor, patch: patch, build: nextBuild);
    }
  }

  String get versionName => '$major.$minor.$patch';

  @override
  String toString() => '$major.$minor.$patch+$build';

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.major == major &&
      other.minor == minor &&
      other.patch == patch &&
      other.build == build;

  @override
  int get hashCode => Object.hash(major, minor, patch, build);
}

class BumpResult {
  const BumpResult({
    required this.previousVersion,
    required this.nextVersion,
    required this.updatedContent,
  });

  final AppVersion previousVersion;
  final AppVersion nextVersion;
  final String updatedContent;
}

final RegExp _pubspecVersionLine = RegExp(
  r'^(version:\s*)([^\s#]+)(.*)$',
  multiLine: true,
);

/// Computes the updated pubspec content without mutating disk.
BumpResult computePubspecBump(String pubspecContent, BumpType type) {
  final match = _pubspecVersionLine.firstMatch(pubspecContent);
  if (match == null) {
    throw const FormatException('Could not find a "version:" entry in pubspec.yaml.');
  }

  final rawVersion = match.group(2)!;
  final current = AppVersion.parse(rawVersion);
  final next = current.bump(type);

  final updated = pubspecContent.replaceFirstMapped(
    _pubspecVersionLine,
    (m) => '${m.group(1)}$next${m.group(3)}',
  );

  return BumpResult(
    previousVersion: current,
    nextVersion: next,
    updatedContent: updated,
  );
}

void _printUsage() {
  stdout.writeln('''
Usage: dart run tool/bump_version.dart [major|minor|patch|build] [options]

Defaults to "patch" if no bump type is provided.

Options:
  --dry-run           Preview the version bump without modifying pubspec.yaml
  --commit            Stage pubspec.yaml and commit the version bump
  --skip-ci           Append "[skip ci]" to the commit message (requires --commit)
  --tag               Create an annotated git tag "v<version>"
  --pubspec <path>    Path to pubspec.yaml (default: pubspec.yaml)
  -h, --help          Show this help message
''');
}

void _runGit(List<String> args) {
  final result = Process.runSync('git', args);
  if (result.exitCode != 0) {
    final err = (result.stderr as String).trim();
    throw ProcessException('git', args, err, result.exitCode);
  }
}

void main(List<String> args) {
  BumpType bumpType = BumpType.patch;
  var bumpTypeProvided = false;
  var dryRun = false;
  var commit = false;
  var skipCi = false;
  var tag = false;
  var pubspecPath = 'pubspec.yaml';

  try {
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if (arg == '-h' || arg == '--help') {
        _printUsage();
        return;
      } else if (arg == '--dry-run') {
        dryRun = true;
      } else if (arg == '--commit') {
        commit = true;
      } else if (arg == '--skip-ci') {
        skipCi = true;
      } else if (arg == '--tag') {
        tag = true;
      } else if (arg == '--pubspec') {
        if (i + 1 >= args.length) {
          throw const FormatException('Missing value for --pubspec.');
        }
        pubspecPath = args[++i];
      } else if (arg.startsWith('-')) {
        throw FormatException('Unknown option "$arg".');
      } else if (!bumpTypeProvided) {
        bumpType = BumpType.parse(arg);
        bumpTypeProvided = true;
      } else {
        throw FormatException('Unexpected argument "$arg".');
      }
    }

    final pubspecFile = File(pubspecPath);
    if (!pubspecFile.existsSync()) {
      throw FileSystemException('pubspec file not found', pubspecPath);
    }

    final content = pubspecFile.readAsStringSync();
    final result = computePubspecBump(content, bumpType);

    if (dryRun) {
      stdout.writeln(
        '[dry-run] ${result.previousVersion} -> ${result.nextVersion} (${bumpType.name})',
      );
      return;
    }

    pubspecFile.writeAsStringSync(result.updatedContent);
    stdout.writeln(
      'Bumped version: ${result.previousVersion} -> ${result.nextVersion} (${bumpType.name})',
    );

    if (commit) {
      final message = skipCi
          ? 'chore: bump version to ${result.nextVersion} [skip ci]'
          : 'chore: bump version to ${result.nextVersion}';
      _runGit(['add', pubspecPath]);
      _runGit(['commit', '-m', message]);
      stdout.writeln('Committed: $message');
    }

    if (tag) {
      final tagName = 'v${result.nextVersion}';
      _runGit(['tag', '-a', tagName, '-m', 'Release $tagName']);
      stdout.writeln('Created tag: $tagName');
    }
  } on Object catch (error) {
    stderr.writeln('Error: $error');
    exitCode = 1;
  }
}
