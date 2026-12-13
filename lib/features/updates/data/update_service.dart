import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/release_info.dart';
import 'update_config.dart';

/// Fetches the newest published release from the GitHub Releases API.
typedef ReleaseFetcher = Future<ReleaseInfo?> Function(String repo);

/// Latest non-draft, non-prerelease release of [repo], or null when none has
/// been published. Throws on network / API errors.
Future<ReleaseInfo?> fetchLatestRelease(String repo) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client
        .getUrl(Uri.parse('https://api.github.com/repos/$repo/releases/latest'))
        .timeout(const Duration(seconds: 15));
    req.headers.set('Accept', 'application/vnd.github+json');
    req.headers.set('User-Agent', 'FOCUS-app');
    final res = await req.close().timeout(const Duration(seconds: 15));
    final text = await res.transform(utf8.decoder).join();
    if (res.statusCode == 404) return null; // no release published yet
    if (res.statusCode != 200) {
      throw HttpException('GitHub answered ${res.statusCode}');
    }
    return ReleaseInfo.fromJson(jsonDecode(text) as Map<String, dynamic>);
  } finally {
    client.close(force: true);
  }
}

/// Outcome of one update check.
enum UpdateStatus { idle, checking, available, upToDate, error, notConfigured }

class UpdateState {
  const UpdateState({this.status = UpdateStatus.idle, this.release});

  final UpdateStatus status;

  /// The newer release when [status] is [UpdateStatus.available].
  final ReleaseInfo? release;

  /// True while a newer release is known. A re-check in progress keeps the
  /// previously found release, so opening Settings never hides the dot.
  bool get hasUpdate =>
      release != null &&
      (status == UpdateStatus.available || status == UpdateStatus.checking);
}

/// Compares the latest release with [currentVersion].
Future<UpdateState> checkForUpdate({
  required UpdateConfig config,
  required ReleaseFetcher fetch,
  String currentVersion = kAppVersion,
}) async {
  if (!config.isConfigured) {
    return const UpdateState(status: UpdateStatus.notConfigured);
  }
  try {
    final latest = await fetch(config.repo);
    if (latest != null && isNewerVersion(latest.version, currentVersion)) {
      return UpdateState(status: UpdateStatus.available, release: latest);
    }
    return const UpdateState(status: UpdateStatus.upToDate);
  } catch (_) {
    return const UpdateState(status: UpdateStatus.error);
  }
}
