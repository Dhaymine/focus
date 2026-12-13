/// Version of this build. Keep in sync with `version:` in pubspec.yaml (a test
/// checks it). CI may override it with `--dart-define=APP_VERSION=x.y.z`.
const String kAppVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.1.0',
);

/// A published GitHub release: only what the developer wrote.
class ReleaseInfo {
  const ReleaseInfo({
    required this.tag,
    required this.name,
    required this.body,
    this.publishedAt,
  });

  /// Git tag, e.g. `v1.2.0`.
  final String tag;

  /// Release title (may be empty).
  final String name;

  /// Release description exactly as published (Markdown).
  final String body;

  final DateTime? publishedAt;

  /// Version number without a leading `v`, e.g. `1.2.0`.
  String get version => normalizeVersion(tag);

  factory ReleaseInfo.fromJson(Map<String, dynamic> j) => ReleaseInfo(
    tag: (j['tag_name'] as String?) ?? '',
    name: (j['name'] as String?) ?? '',
    body: (j['body'] as String?) ?? '',
    publishedAt: DateTime.tryParse((j['published_at'] as String?) ?? ''),
  );
}

/// Display form with a lowercase `v` prefix: `1.1.0` / `V1.1.0` → `v1.1.0`.
/// Only for showing; comparisons use [normalizeVersion].
String displayVersion(String v) => 'v${normalizeVersion(v)}';

/// `v1.2.3`, `V1.2.3-beta` → `1.2.3-beta`.
String normalizeVersion(String v) {
  final t = v.trim();
  return (t.startsWith('v') || t.startsWith('V')) ? t.substring(1) : t;
}

List<int> _parts(String v) {
  final core = normalizeVersion(v).split(RegExp(r'[-+]')).first;
  return core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
}

/// True when [candidate] is a strictly newer version than [current].
bool isNewerVersion(String candidate, String current) {
  final a = _parts(candidate);
  final b = _parts(current);
  final n = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}
