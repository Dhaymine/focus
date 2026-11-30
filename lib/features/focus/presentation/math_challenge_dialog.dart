import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/new_strings.dart';
import '../domain/math_challenge.dart';

/// Returns true when all three questions were answered correctly.
Future<bool> showMathChallenge(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _MathDialog(),
  );
  return ok == true;
}

class _MathDialog extends StatefulWidget {
  const _MathDialog();

  @override
  State<_MathDialog> createState() => _MathDialogState();
}

class _MathDialogState extends State<_MathDialog> {
  late List<MathQuestion> _questions;
  final _controller = TextEditingController();
  int _index = 0;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _questions = makeChallenge();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = int.tryParse(_controller.text.trim());
    if (value == _questions[_index].answer) {
      if (_index == _questions.length - 1) {
        Navigator.pop(context, true);
        return;
      }
      setState(() {
        _index++;
        _wrong = false;
        _controller.clear();
      });
    } else {
      // A mistake starts over with three new questions.
      setState(() {
        _questions = makeChallenge();
        _index = 0;
        _wrong = true;
        _controller.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ns = NewStrings.of(context);
    final theme = Theme.of(context);
    final q = _questions[_index];

    return AlertDialog(
      title: Text(ns.t('mathTitle')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ns.t('mathIntro')),
          const SizedBox(height: 16),
          Text(
            ns.t('mathProgress', {'n': '${_index + 1}', 'total': '3'}),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          // Numbers and symbols read left to right, even in Arabic.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '${q.text} = ?',
              style: theme.textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(labelText: ns.t('mathAnswer')),
            ),
          ),
          if (_wrong) ...[
            const SizedBox(height: 8),
            Text(
              ns.t('mathWrong'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _submit, child: Text(ns.t('mathCheck'))),
      ],
    );
  }
}
