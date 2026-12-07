/// Parsed semantic version (`major.minor.patch`) supporting release tags like
/// `v1.7.0` or pubspec versions like `1.7.0+15`.
class AppVersion implements Comparable<AppVersion> {
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
  });

  final int major;
  final int minor;
  final int patch;

  String get display => 'v$major.$minor.$patch';
  String get rawNumeric => '$major.$minor.$patch';

  static AppVersion? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    var clean = raw.trim();
    if (clean.isEmpty) {
      return null;
    }
    if (clean.startsWith('v') || clean.startsWith('V')) {
      clean = clean.substring(1).trim();
    }
    final plusIndex = clean.indexOf('+');
    if (plusIndex != -1) {
      clean = clean.substring(0, plusIndex);
    }
    final dashIndex = clean.indexOf('-');
    if (dashIndex != -1) {
      clean = clean.substring(0, dashIndex);
    }
    final parts = clean.split('.');
    if (parts.length < 2 || parts.length > 3) {
      return null;
    }
    final major = int.tryParse(parts[0].trim());
    final minor = int.tryParse(parts[1].trim());
    final patch = parts.length == 3 ? int.tryParse(parts[2].trim()) : 0;
    if (major == null || minor == null || patch == null) {
      return null;
    }
    if (major < 0 || minor < 0 || patch < 0) {
      return null;
    }
    return AppVersion(major: major, minor: minor, patch: patch);
  }

  bool isNewerThan(AppVersion other) => compareTo(other) > 0;

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) {
      return major.compareTo(other.major);
    }
    if (minor != other.minor) {
      return minor.compareTo(other.minor);
    }
    return patch.compareTo(other.patch);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppVersion &&
        other.major == major &&
        other.minor == minor &&
        other.patch == patch;
  }

  @override
  int get hashCode => Object.hash(major, minor, patch);
}

/// Metadata for an available Nudge release published on GitHub Releases.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.tagName,
    required this.version,
    required this.releaseNotes,
    required this.apkDownloadUrl,
    required this.apkFileName,
    required this.apkSizeBytes,
    required this.htmlUrl,
    this.publishedAt,
  });

  final String tagName;
  final AppVersion version;
  final String releaseNotes;
  final Uri apkDownloadUrl;
  final String apkFileName;
  final int apkSizeBytes;
  final Uri htmlUrl;
  final DateTime? publishedAt;
}

/// Outcome of attempting to invoke the Android package installer for an APK.
enum ApkInstallLaunchResult { launched, needsUnknownSourcesPermission, failed }
