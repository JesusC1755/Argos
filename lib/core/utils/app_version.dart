/// Versión `X.Y.Z` de la app o de un release (`v0.2.0` o `0.2.0+3`). Se compara número a número,
/// así que `0.10.0` es mayor que `0.9.0`.
class AppVersion implements Comparable<AppVersion> {
  static final RegExp _pattern = RegExp(r'^\s*v?(\d+)\.(\d+)\.(\d+)');

  final int major;
  final int minor;
  final int patch;

  const AppVersion(this.major, this.minor, this.patch);

  /// Lee la versión de [text]; null si no empieza con `X.Y.Z`.
  static AppVersion? parse(String? text) {
    final match = text == null ? null : _pattern.firstMatch(text);
    if (match == null) return null;
    return AppVersion(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!));
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) => other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}
