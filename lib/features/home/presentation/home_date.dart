import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/regional.dart';

/// Today's date as a plain, prominent page heading on the Home background.
///
/// No card, border or fill around it. It follows the current language (and
/// RTL), and updates itself when the calendar day changes.
class HomeDate extends StatefulWidget {
  const HomeDate({super.key, this.now = DateTime.now});

  /// Clock, replaceable in tests.
  final DateTime Function() now;

  @override
  State<HomeDate> createState() => _HomeDateState();
}

class _HomeDateState extends State<HomeDate> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleNextDay();
  }

  void _scheduleNextDay() {
    final now = widget.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _timer?.cancel();
    _timer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        if (!mounted) return;
        setState(() {});
        _scheduleNextDay();
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localeName = Localizations.localeOf(context).toString();
    final today = localizeDigits(
      localeName,
      DateFormat.yMMMMEEEEd(localeName).format(widget.now()),
    );

    return Semantics(
      header: true,
      child: SizedBox(
        width: double.infinity,
        child: Text(
          today,
          style: theme.textTheme.headlineLarge?.copyWith(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 1.2,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
