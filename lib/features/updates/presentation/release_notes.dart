import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// One parsed line of a release description.
enum NoteKind { heading, bullet, paragraph, gap }

class NoteLine {
  const NoteLine(this.kind, this.text, {this.level = 0});

  final NoteKind kind;
  final String text;
  final int level;
}

/// Splits a GitHub release description (Markdown) into displayable lines.
/// Only the developer's own text is kept; nothing is added.
List<NoteLine> parseReleaseNotes(String body) {
  final out = <NoteLine>[];
  for (final raw in body.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trimRight();
    final t = line.trim();
    if (t.isEmpty) {
      if (out.isNotEmpty && out.last.kind != NoteKind.gap) {
        out.add(const NoteLine(NoteKind.gap, ''));
      }
      continue;
    }
    final h = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(t);
    if (h != null) {
      out.add(NoteLine(NoteKind.heading, h[2]!.trim(), level: h[1]!.length));
      continue;
    }
    final b = RegExp(r'^[-*+]\s+(.*)$').firstMatch(t);
    if (b != null) {
      final indent = line.length - line.trimLeft().length;
      out.add(NoteLine(NoteKind.bullet, b[1]!, level: indent >= 2 ? 1 : 0));
      continue;
    }
    final n = RegExp(r'^\d+[.)]\s+(.*)$').firstMatch(t);
    if (n != null) {
      out.add(NoteLine(NoteKind.bullet, n[1]!));
      continue;
    }
    if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(t)) continue;
    out.add(NoteLine(NoteKind.paragraph, t));
  }
  while (out.isNotEmpty && out.last.kind == NoteKind.gap) {
    out.removeLast();
  }
  return out;
}

/// Inline Markdown: **bold**, `code`, [text](url) → text.
List<InlineSpan> inlineSpans(String text, TextStyle base) {
  final spans = <InlineSpan>[];
  final re = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)\]\([^)]*\)');
  var i = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > i) {
      spans.add(TextSpan(text: text.substring(i, m.start), style: base));
    }
    if (m[1] != null) {
      spans.add(
        TextSpan(
          text: m[1],
          style: base.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    } else if (m[2] != null) {
      spans.add(
        TextSpan(
          text: m[2],
          style: base.copyWith(fontFamily: 'monospace'),
        ),
      );
    } else {
      spans.add(TextSpan(text: m[3], style: base));
    }
    i = m.end;
  }
  if (i < text.length)
    spans.add(TextSpan(text: text.substring(i), style: base));
  return spans;
}

/// Readable rendering of a release description: headings (New Features,
/// Bug Fixes, ...), bullet lists and paragraphs.
class ReleaseNotes extends StatelessWidget {
  const ReleaseNotes({super.key, required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final text = theme.textTheme.bodyMedium!.copyWith(height: 1.45);
    final lines = parseReleaseNotes(body);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines.length; i++)
          switch (lines[i].kind) {
            NoteKind.gap => const SizedBox(height: 8),
            NoteKind.heading => Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6, bottom: 4),
              child: Text.rich(
                TextSpan(
                  children: inlineSpans(
                    lines[i].text,
                    theme.textTheme.titleSmall!.copyWith(
                      fontWeight: FontWeight.w800,
                      color: palette.selectedText,
                    ),
                  ),
                ),
              ),
            ),
            NoteKind.bullet => Padding(
              padding: EdgeInsetsDirectional.only(
                start: lines[i].level * 18.0,
                bottom: 4,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 10),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: palette.selected,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: inlineSpans(lines[i].text, text)),
                    ),
                  ),
                ],
              ),
            ),
            NoteKind.paragraph => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text.rich(
                TextSpan(children: inlineSpans(lines[i].text, text)),
              ),
            ),
          },
      ],
    );
  }
}
