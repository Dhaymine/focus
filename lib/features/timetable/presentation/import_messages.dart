import '../../../core/localization/ui_strings.dart';
import '../domain/excel_import_models.dart';

/// Left-to-right mark. In an Arabic sentence, a time range such as 20:00–21:00
/// would otherwise show its two halves in reverse order.
const String _ltr = '\u200E';

/// The sentence for one problem found while reading the Excel file.
///
/// [rtl] is true for a right-to-left language: text taken from the file (times,
/// cell names) is then marked left-to-right so it displays in its own order.
String issueMessage(UiStrings ui, ImportIssue issue, {bool rtl = false}) {
  final mark = rtl ? _ltr : '';
  final reason = issue.args['reason'];
  return ui.t('xlIssue_${issue.code.name}', {
    'cell': issue.cell == null ? '' : '$mark${issue.cell}',
    'text': '$mark${issue.args['text'] ?? ''}',
    'count': issue.args['count'] ?? '',
    'reason': reason == null ? '' : ui.t('xlReason_$reason'),
  });
}

/// Why a whole file could not be read.
String failureMessage(UiStrings ui, ImportFailure failure) =>
    ui.t('xlFail_${failure.name}');
