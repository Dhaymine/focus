class Remaining {
  const Remaining(
    this.days,
    this.hours,
    this.minutes,
    this.seconds,
    this.passed,
  );

  final int days;
  final int hours;
  final int minutes;
  final int seconds;
  final bool passed;
}

Remaining remainingUntil(DateTime target, DateTime now) {
  final diff = target.difference(now);
  if (diff.inMilliseconds <= 0) return const Remaining(0, 0, 0, 0, true);
  final total = (diff.inMilliseconds / 1000).ceil();
  return Remaining(
    total ~/ 86400,
    (total % 86400) ~/ 3600,
    (total % 3600) ~/ 60,
    total % 60,
    false,
  );
}
