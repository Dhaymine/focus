import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/focus/domain/block_windows.dart';
import 'package:focus/features/focus/domain/focus_models.dart';

void main() {
  String show(List<BlockSegment> l) => l.map((s) => s.toString()).join(' ; ');

  test('overlapping sources are united and split at the changes', () {
    final r = buildSegments([
      SourceWindow(0, 10, ['a'], [], const []),
      SourceWindow(5, 15, [], ['x.com'], const []),
    ], lock: true);
    expect(show(r), '0-5|a||  ; 5-10|a|x.com| ; 10-15||x.com|'
        .replaceAll('  ', '')
        .replaceAll(' ;', ' ;'));
  });

  test('touching windows with the same content are merged', () {
    final r = buildSegments([
      SourceWindow(0, 10, ['a'], [], const []),
      SourceWindow(10, 20, ['a'], [], const []),
    ], lock: true);
    expect(r.length, 1);
    expect(r.first.startMs, 0);
    expect(r.first.endMs, 20);
  });

  test('a lock-only source still produces a segment', () {
    final r = buildSegments([
      SourceWindow(0, 10, [], [], const ['com.android.settings']),
    ], lock: false);
    expect(r.length, 1);
    expect(r.first.extra, ['com.android.settings']);
    expect(r.first.lock, isFalse);
  });

  test('sources with nothing to block give no segment', () {
    expect(buildSegments([SourceWindow(0, 10, [], [], const [])], lock: true),
        isEmpty);
  });

  test('normalizeSite accepts addresses and rejects junk', () {
    expect(normalizeSite('  HTTPS://www.YouTube.com/watch?v=1 '),
        'youtube.com');
    expect(normalizeSite('m.facebook.com:8080/x'), 'm.facebook.com');
    expect(normalizeSite('localhost'), isNull);
    expect(normalizeSite('not a site'), isNull);
  });
}
