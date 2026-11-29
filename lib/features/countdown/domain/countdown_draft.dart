class CountdownDraft {
  const CountdownDraft({
    this.id,
    required this.title,
    required this.targetAt,
    this.colorValue = 0xFF7C5CFF,
    this.importance = 1,
    this.isFavorite = false,
    this.notifyEnabled = true,
    this.backgroundPath,
  });

  /// null = new event.
  final String? id;
  final String title;
  final DateTime targetAt;
  final int colorValue;
  final int importance;
  final bool isFavorite;
  final bool notifyEnabled;
  final String? backgroundPath;
}
