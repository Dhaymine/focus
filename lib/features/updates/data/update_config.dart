/// Where updates come from. Both values are injected at build time by CI
/// (`--dart-define=FOCUS_REPO=${{ github.repository }}`); nothing is hardcoded.
class UpdateConfig {
  const UpdateConfig({required this.repo, required this.siteUrl});

  /// `owner/name` of the GitHub repository publishing the releases.
  final String repo;

  /// Official FOCUS website (GitHub Pages).
  final String siteUrl;

  bool get isConfigured => repo.contains('/');

  static const _repo = String.fromEnvironment('FOCUS_REPO');
  static const _site = String.fromEnvironment('FOCUS_SITE_URL');

  /// The build-time configuration. The site defaults to the repository's
  /// GitHub Pages address (the same one the website workflow deploys to).
  factory UpdateConfig.fromEnvironment() => UpdateConfig(
    repo: _repo,
    siteUrl: _site.isNotEmpty ? _site : pagesUrlFor(_repo),
  );
}

/// GitHub Pages address of `owner/name`.
String pagesUrlFor(String repo) {
  final p = repo.split('/');
  if (p.length != 2 || p[0].isEmpty || p[1].isEmpty) return '';
  final host = '${p[0].toLowerCase()}.github.io';
  return p[1].toLowerCase() == host
      ? 'https://$host/'
      : 'https://$host/${p[1]}/';
}
