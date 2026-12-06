import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'android_vpn_blocking_service.dart';
import 'blocking_service.dart';
import 'linux_blocking_service.dart';
import 'windows_firewall_blocking_service.dart';

final blockingServiceProvider = Provider<BlockingService>((ref) {
  if (Platform.isAndroid) return AndroidVpnBlockingService();
  if (Platform.isWindows) return WindowsFirewallBlockingService();
  if (Platform.isLinux) return LinuxBlockingService();
  return const UnsupportedBlockingService();
});
