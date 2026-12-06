import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/focus/data/linux_blocking_service.dart';

void main() {
  test('hosts script tags every line it adds and backs the file up once', () {
    final s = LinuxBlockingService.hostsScript(['youtube.com', 'reddit.com']);
    expect(s, contains('hosts.focus.bak'));
    expect(s, contains('0.0.0.0 youtube.com # FOCUS_BLOCK'));
    expect(s, contains('0.0.0.0 www.youtube.com # FOCUS_BLOCK'));
    expect(s, contains(':: reddit.com # FOCUS_BLOCK'));
    // Old entries are removed before the new ones are added.
    expect(s.indexOf("grep -v '# FOCUS_BLOCK'"),
        lessThan(s.indexOf('0.0.0.0 youtube.com')));
  });

  test('an empty site list only removes entries', () {
    final s = LinuxBlockingService.hostsScript(const []);
    expect(s, contains("grep -v '# FOCUS_BLOCK'"));
    expect(s, isNot(contains('0.0.0.0')));
  });
}
