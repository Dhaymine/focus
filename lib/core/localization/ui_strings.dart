import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart';

/// Texts for the timetable and the strict-mode toggle (en, fr, ar, es).
class UiStrings {
  UiStrings._(this._m);

  final Map<String, String> _m;

  factory UiStrings.of(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return UiStrings._(_all[lang] ?? _all['en']!);
  }

  /// Every language's texts, for tests that check the translations are complete.
  @visibleForTesting
  static Map<String, Map<String, String>> get debugAll => _all;

  String t(String key, [Map<String, String> args = const {}]) {
    var s = _m[key] ?? _all['en']![key] ?? key;
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  static const Map<String, Map<String, String>> _all = {
    'en': {
      'on': 'ON',
      'off': 'OFF',
      'strictOnLabel': 'Strict mode: ON',
      'strictOffLabel': 'Strict mode: OFF',
      'strictTapOn': 'Turn on strict mode',
      'strictTapOff': 'Turn off strict mode',
      'strictLockedNow': 'Locked until the current study session ends.',
      'ttTitle': 'Timetable',
      'ttBtn': 'Timetable',
      'sbShow': 'Show sidebar',
      'sbHide': 'Hide',
      'statsTrends': 'Trends',
      'thSystemDesc': 'Follows your device appearance',
      'thLightDesc': 'Always use the light theme',
      'thDarkDesc': 'Always use the dark theme',
      'sbResize': 'Resize sidebar',
      'ttThisWeek': 'This week',
      'ttHint': 'Tap a time slot to add an activity. Tap an activity to edit it.',
      'ttNewSlot': 'New activity',
      'ttEditSlot': 'Edit activity',
      'ttNewTask': 'New task',
      'ttExisting': 'Existing task',
      'ttPickTask': 'Choose a task',
      'ttNoFree': 'No unscheduled tasks. Create one in Tasks, or use "New task".',
      'ttName': 'Name',
      'ttDays': 'Days',
      'ttDay': 'Day',
      'ttStart': 'Start',
      'ttEnd': 'End',
      'ttDuration': 'Duration',
      'ttColor': 'Color',
      'ttDone': 'Completed',
      'ttUnschedule': 'Remove from timetable',
      'ttDeleteTask': 'Delete task',
      'ttErrName': 'Enter a name',
      'ttErrTime': 'The end must be after the start (up to midnight, 00:00).',
      'ttErrTask': 'Choose a task',
      'ttErrDay': 'Choose at least one day',
      'ttCopyWeek': 'Copy this week to next week',
      'ttCopyConfirm':
          'Every activity of this week will be copied to the next week as new tasks.',
      'ttCopied': '{n} activities copied',
      'ttNote':
          'An activity in the timetable is a normal task: it also appears in your task list, and changing its deadline or estimated time there moves it here. The timetable is not synced to the cloud.',
      'xlMenuTemplate': 'Download Excel Template',
      'xlSheet': 'Timetable',
      'xlTitle': 'Weekly timetable',
      'xlHint':
          'Fill in your activities, save the file, then import it into FOCUS.',
      'xlTimeHeader': 'Time',
      'xlNote1':
          'Type an activity name in a day column. For a longer activity, merge the cells it covers and give them a background color.',
      'xlNote2':
          'For an exact time, write the range in the cell: Activity 08:00–10:20 (08:00-10:20 and 08:00 to 10:20 also work). A written time range always overrides the cell position.',
      'xlNote3':
          'Two activities in the same half hour: put each one in its own free cell of that day, with its own time range and color.',
      'xlNote4':
          'A cell has only one background color, so never put activities of different colors in the same cell.',
      'xlNote5':
          'Do not change the time column, and do not insert or delete rows or columns.',
      'xlSaved': 'Template saved: {path}',
      'xlSaveFailed': 'The Excel template could not be saved.',
      'xlMenuImport': 'Import Excel Timetable',
      'xlMenuExport': 'Export Timetable to Excel',
      'xlExported': '{n} activities exported: {path}',
      'xlExportEmpty': 'This week has no activities to export.',
      'xlExportFailed': 'The timetable could not be exported.',
      'xlExportSkipped': '{n} activities could not be written because that day has no free cell left.',
      'xlExportMoved': '{n} activities share a half hour with another one. Each has its own cell with its exact time written in it.',
      'xlImporting': 'Importing…',
      'xlImported': '{n} activities imported',
      'xlImportFailed':
          'The activities could not be imported. Nothing was changed.',
      'xlCantReadTitle': 'This file cannot be imported',
      'xlOk': 'OK',
      'xlCancel': 'Cancel',
      'xlFail_notAnXlsx': 'This is not an Excel (.xlsx) file.',
      'xlFail_unsupportedFormat':
          'This spreadsheet format is not supported. Save it as an Excel Workbook (.xlsx), without a password.',
      'xlFail_corruptFile':
          'The file is damaged or incomplete and cannot be read.',
      'xlFail_tooLarge': 'The file is too large to import.',
      'xlFail_notATimetable':
          'This is not a timetable made from the FOCUS template: the time column (00:00–00:30 …) was not found.',
      'xlFail_weekdayColumns':
          'The weekday columns could not be identified. Use the template from "Download Excel Template" and keep its day names in row 3.',
      'xlPreviewTitle': 'Import preview',
      'xlFile': 'File: {name}',
      'xlSummary': 'Activities to import: {n}',
      'xlNoActivities': 'No activity was found in this file.',
      'xlWeekLabel': 'Import into the week of',
      'xlWeekPrev': 'Previous week',
      'xlWeekNext': 'Next week',
      'xlExistingInWeek': 'This week already has {n} activities.',
      'xlModeAdd': 'Add to them',
      'xlModeAddHint': 'The activities already there stay.',
      'xlModeReplace': 'Replace them',
      'xlModeReplaceHint':
          'They are taken out of the timetable. Their tasks stay in your task list.',
      'xlReplaceConfirmTitle': 'Replace this week?',
      'xlReplaceConfirmBody':
          "{removed} activities will be taken out of this week's timetable (their tasks stay in your task list) and {added} will be imported.",
      'xlReplaceConfirmButton': 'Replace and import',
      'xlConfirm': 'Import {n} activities',
      'xlOverlapsTitle': 'Overlapping activities',
      'xlOverlapsSummary':
          '{n} pairs of imported activities overlap in time. They are imported as they are and shown side by side.',
      'xlOverlapItem': '{day}: {a} ({ta}) overlaps {b} ({tb})',
      'xlOverlapsMore': 'and {n} more',
      'xlConflictExisting':
          '{n} imported activities overlap activities already in this week.',
      'xlConflictIdentical':
          '{n} imported activities are identical to ones already in this week (importing the same file twice?). Choose "Replace them" to avoid duplicates.',
      'xlIssuesTitle': 'Things to check ({n})',
      'xlSevError': 'Skipped',
      'xlSevWarning': 'Warning',
      'xlSevInfo': 'Note',
      'xlActivitiesTitle': 'Activities',
      'xlTimeWritten': 'time written in the file',
      'xlTimeFromCell': 'time from the cell position',
      'xlColorAuto': 'automatic color',
      'xlIssue_missingTimeRows':
          '{count} time rows are missing from the sheet. Cells in those rows cannot be placed.',
      'xlIssue_duplicateTimeRows':
          'The time label in {cell} repeats an earlier one and is ignored.',
      'xlIssue_unmappedRow':
          '{cell} is in a row without a time label and was skipped.',
      'xlIssue_headersFromMarker':
          'The weekday names could not be read; the column order saved in the file was used.',
      'xlIssue_mergeAcrossDays':
          '{cell} spans several days: it is imported once for each day.',
      'xlIssue_mergeExtendsOutsideGrid':
          '{cell} reaches outside the timetable: only the part inside is used.',
      'xlIssue_mergeIncludesTimeColumn':
          '{cell} includes the time column and was skipped.',
      'xlIssue_hiddenTextInMerge':
          '{cell} holds text hidden under a merged cell. It was not imported.',
      'xlIssue_unreadableCell':
          '{cell} contains an error or a yes/no value and was skipped.',
      'xlIssue_dateOrTimeCell':
          '{cell} contains a date or time value instead of text and was skipped. Type the activity name as text.',
      'xlIssue_missingName':
          '{cell} has a color or a time but no activity name, so it was skipped.',
      'xlIssue_invalidTime':
          '{cell}: "{text}" is not a valid time range ({reason}). The activity was skipped.',
      'xlIssue_timeWithoutRange':
          '{cell}: "{text}" has a time without an end time. Write a range like 18:00–19:00 to set the time; the cell position was used.',
      'xlIssue_timeOutsideCell':
          '{cell}: the written time {text} is far from the cell it is in. The written time was used.',
      'xlIssue_unsupportedFill':
          '{cell} has a pattern or gradient fill: the activity was imported without a color.',
      'xlIssue_noActivities':
          'No activities were found. Write activity names in the day columns of the template.',
      'xlReason_invalidClock': 'not a real clock time',
      'xlReason_outOfDay': 'outside 00:00–24:00',
      'xlReason_notIncreasing':
          'the end must be later than the start; an activity cannot cross midnight',
      'ttPickColor': 'Pick a color',
      'ttHue': 'Hue',
      'ttSat': 'Saturation',
      'ttBright': 'Brightness',
      'ttSaved': 'Saved names',
      'ttSavedHint':
          'Tap a name to fill its name and color. Tap × to forget it. Names are saved when you save an activity with a color.',
    },
    'fr': {
      'on': 'ON',
      'off': 'OFF',
      'strictOnLabel': 'Mode strict : ACTIVÉ',
      'strictOffLabel': 'Mode strict : DÉSACTIVÉ',
      'strictTapOn': 'Activer le mode strict',
      'strictTapOff': 'Désactiver le mode strict',
      'strictLockedNow': "Verrouillé jusqu'à la fin de la session d'étude en cours.",
      'ttTitle': 'Emploi du temps',
      'ttBtn': 'Emploi du temps',
      'sbShow': 'Afficher la barre latérale',
      'sbHide': 'Masquer',
      'statsTrends': 'Tendances',
      'thSystemDesc': 'Suit l\'apparence de votre appareil',
      'thLightDesc': 'Toujours utiliser le thème clair',
      'thDarkDesc': 'Toujours utiliser le thème sombre',
      'sbResize': 'Redimensionner la barre latérale',
      'ttThisWeek': 'Cette semaine',
      'ttHint':
          "Touchez un créneau pour ajouter une activité. Touchez une activité pour la modifier.",
      'ttNewSlot': 'Nouvelle activité',
      'ttEditSlot': "Modifier l'activité",
      'ttNewTask': 'Nouvelle tâche',
      'ttExisting': 'Tâche existante',
      'ttPickTask': 'Choisir une tâche',
      'ttNoFree':
          "Aucune tâche non planifiée. Créez-en une dans Tâches, ou utilisez « Nouvelle tâche ».",
      'ttName': 'Nom',
      'ttDays': 'Jours',
      'ttDay': 'Jour',
      'ttStart': 'Début',
      'ttEnd': 'Fin',
      'ttDuration': 'Durée',
      'ttColor': 'Couleur',
      'ttDone': 'Terminée',
      'ttUnschedule': "Retirer de l'emploi du temps",
      'ttDeleteTask': 'Supprimer la tâche',
      'ttErrName': 'Saisissez un nom',
      'ttErrTime': "La fin doit être après le début (jusqu'à minuit, 00:00).",
      'ttErrTask': 'Choisissez une tâche',
      'ttErrDay': 'Choisissez au moins un jour',
      'ttCopyWeek': 'Copier cette semaine vers la suivante',
      'ttCopyConfirm':
          'Toutes les activités de cette semaine seront copiées vers la semaine suivante comme nouvelles tâches.',
      'ttCopied': '{n} activités copiées',
      'ttNote':
          "Une activité de l'emploi du temps est une tâche normale : elle apparaît aussi dans votre liste de tâches, et modifier sa date limite ou sa durée estimée là-bas la déplace ici. L'emploi du temps n'est pas synchronisé dans le cloud.",
      'xlMenuTemplate': 'Télécharger le modèle Excel',
      'xlSheet': 'Emploi du temps',
      'xlTitle': 'Emploi du temps hebdomadaire',
      'xlHint':
          'Remplissez vos activités, enregistrez le fichier, puis importez-le dans FOCUS.',
      'xlTimeHeader': 'Heure',
      'xlNote1':
          "Saisissez le nom d'une activité dans une colonne de jour. Pour une activité plus longue, fusionnez les cellules concernées et donnez-leur une couleur de fond.",
      'xlNote2':
          "Pour une heure précise, écrivez la plage dans la cellule : Activité 08:00–10:20 (08:00-10:20 et 08:00 to 10:20 fonctionnent aussi). Une plage horaire écrite l'emporte toujours sur la position de la cellule.",
      'xlNote3':
          'Deux activités dans la même demi-heure : placez chacune dans sa propre cellule libre de ce jour, avec sa plage horaire et sa couleur.',
      'xlNote4':
          "Une cellule n'a qu'une seule couleur de fond : ne placez jamais dans la même cellule des activités de couleurs différentes.",
      'xlNote5':
          "Ne modifiez pas la colonne des heures et n'insérez ni ne supprimez de lignes ou de colonnes.",
      'xlSaved': 'Modèle enregistré : {path}',
      'xlSaveFailed': "Le modèle Excel n'a pas pu être enregistré.",
      'xlMenuImport': 'Importer un emploi du temps Excel',
      'xlMenuExport': 'Exporter l\'emploi du temps vers Excel',
      'xlExported': '{n} activités exportées : {path}',
      'xlExportEmpty': 'Cette semaine ne contient aucune activité à exporter.',
      'xlExportFailed': 'L\'emploi du temps n\'a pas pu être exporté.',
      'xlExportSkipped': '{n} activités n\'ont pas pu être écrites car il ne reste aucune cellule libre ce jour-là.',
      'xlExportMoved': '{n} activités partagent une demi-heure avec une autre. Chacune a sa propre cellule avec son heure exacte écrite dedans.',
      'xlImporting': 'Importation…',
      'xlImported': '{n} activités importées',
      'xlImportFailed': "L'importation a échoué. Rien n'a été modifié.",
      'xlCantReadTitle': 'Ce fichier ne peut pas être importé',
      'xlOk': 'OK',
      'xlCancel': 'Annuler',
      'xlFail_notAnXlsx': "Ce n'est pas un fichier Excel (.xlsx).",
      'xlFail_unsupportedFormat':
          "Ce format de tableur n'est pas pris en charge. Enregistrez-le en classeur Excel (.xlsx), sans mot de passe.",
      'xlFail_corruptFile':
          'Le fichier est endommagé ou incomplet et ne peut pas être lu.',
      'xlFail_tooLarge': 'Le fichier est trop volumineux pour être importé.',
      'xlFail_notATimetable':
          "Ce n'est pas un emploi du temps créé avec le modèle FOCUS : la colonne des heures (00:00–00:30 …) est introuvable.",
      'xlFail_weekdayColumns':
          "Les colonnes des jours n'ont pas pu être identifiées. Utilisez le modèle de « Télécharger le modèle Excel » et gardez les noms des jours à la ligne 3.",
      'xlPreviewTitle': "Aperçu de l'importation",
      'xlFile': 'Fichier : {name}',
      'xlSummary': 'Activités à importer : {n}',
      'xlNoActivities': "Aucune activité n'a été trouvée dans ce fichier.",
      'xlWeekLabel': 'Importer dans la semaine du',
      'xlWeekPrev': 'Semaine précédente',
      'xlWeekNext': 'Semaine suivante',
      'xlExistingInWeek': 'Cette semaine contient déjà {n} activités.',
      'xlModeAdd': 'Ajouter aux existantes',
      'xlModeAddHint': 'Les activités déjà présentes restent.',
      'xlModeReplace': 'Les remplacer',
      'xlModeReplaceHint':
          "Elles sont retirées de l'emploi du temps. Leurs tâches restent dans votre liste de tâches.",
      'xlReplaceConfirmTitle': 'Remplacer cette semaine ?',
      'xlReplaceConfirmBody':
          "{removed} activités seront retirées de l'emploi du temps de cette semaine (leurs tâches restent dans votre liste) et {added} seront importées.",
      'xlReplaceConfirmButton': 'Remplacer et importer',
      'xlConfirm': 'Importer {n} activités',
      'xlOverlapsTitle': 'Activités qui se chevauchent',
      'xlOverlapsSummary':
          "{n} paires d'activités importées se chevauchent. Elles sont importées telles quelles et affichées côte à côte.",
      'xlOverlapItem': '{day} : {a} ({ta}) chevauche {b} ({tb})',
      'xlOverlapsMore': 'et {n} de plus',
      'xlConflictExisting':
          '{n} activités importées chevauchent des activités déjà présentes cette semaine.',
      'xlConflictIdentical':
          '{n} activités importées sont identiques à des activités déjà présentes cette semaine (fichier importé deux fois ?). Choisissez « Les remplacer » pour éviter les doublons.',
      'xlIssuesTitle': 'À vérifier ({n})',
      'xlSevError': 'Ignoré',
      'xlSevWarning': 'Attention',
      'xlSevInfo': 'Note',
      'xlActivitiesTitle': 'Activités',
      'xlTimeWritten': 'heure écrite dans le fichier',
      'xlTimeFromCell': "heure d'après la position de la cellule",
      'xlColorAuto': 'couleur automatique',
      'xlIssue_missingTimeRows':
          "{count} lignes d'heures sont absentes de la feuille. Les cellules qui s'y trouvent ne peuvent pas être placées.",
      'xlIssue_duplicateTimeRows':
          "L'heure en {cell} répète une heure précédente et est ignorée.",
      'xlIssue_unmappedRow':
          '{cell} se trouve sur une ligne sans heure : ignorée.',
      'xlIssue_headersFromMarker':
          "Les noms des jours n'ont pas pu être lus ; l'ordre des colonnes enregistré dans le fichier a été utilisé.",
      'xlIssue_mergeAcrossDays':
          '{cell} couvre plusieurs jours : importée une fois pour chaque jour.',
      'xlIssue_mergeExtendsOutsideGrid':
          "{cell} dépasse de l'emploi du temps : seule la partie à l'intérieur est utilisée.",
      'xlIssue_mergeIncludesTimeColumn':
          '{cell} inclut la colonne des heures : ignorée.',
      'xlIssue_hiddenTextInMerge':
          "{cell} contient du texte caché sous une cellule fusionnée. Il n'a pas été importé.",
      'xlIssue_unreadableCell':
          '{cell} contient une erreur ou une valeur oui/non : ignorée.',
      'xlIssue_dateOrTimeCell':
          "{cell} contient une date ou une heure au lieu de texte : ignorée. Saisissez le nom de l'activité comme texte.",
      'xlIssue_missingName':
          "{cell} a une couleur ou une heure mais pas de nom d'activité : ignorée.",
      'xlIssue_invalidTime':
          "{cell} : « {text} » n'est pas une plage horaire valide ({reason}). L'activité a été ignorée.",
      'xlIssue_timeWithoutRange':
          "{cell} : « {text} » contient une heure sans heure de fin. Écrivez une plage comme 18:00–19:00 pour fixer l'heure ; la position de la cellule a été utilisée.",
      'xlIssue_timeOutsideCell':
          "{cell} : l'heure écrite {text} est très éloignée de la cellule. L'heure écrite a été utilisée.",
      'xlIssue_unsupportedFill':
          "{cell} a un remplissage à motif ou dégradé : l'activité est importée sans couleur.",
      'xlIssue_noActivities':
          'Aucune activité trouvée. Écrivez les noms des activités dans les colonnes des jours du modèle.',
      'xlReason_invalidClock': 'heure inexistante',
      'xlReason_outOfDay': 'hors de 00:00–24:00',
      'xlReason_notIncreasing':
          'la fin doit être après le début ; une activité ne peut pas passer minuit',
      'ttPickColor': 'Choisir une couleur',
      'ttHue': 'Teinte',
      'ttSat': 'Saturation',
      'ttBright': 'Luminosité',
      'ttSaved': 'Noms enregistrés',
      'ttSavedHint':
          "Touchez un nom pour remplir son nom et sa couleur. Touchez × pour l'oublier. Les noms sont enregistrés quand vous enregistrez une activité avec une couleur.",
    },
    'ar': {
      'on': 'مفعّل',
      'off': 'متوقف',
      'strictOnLabel': 'الوضع الصارم: مفعّل',
      'strictOffLabel': 'الوضع الصارم: متوقف',
      'strictTapOn': 'تفعيل الوضع الصارم',
      'strictTapOff': 'إيقاف الوضع الصارم',
      'strictLockedNow': 'مقفل حتى تنتهي جلسة الدراسة الحالية.',
      'ttTitle': 'استعمال الزمن',
      'ttBtn': 'استعمال الزمن',
      'sbShow': 'إظهار الشريط الجانبي',
      'sbHide': 'إخفاء',
      'statsTrends': 'الاتجاهات',
      'thSystemDesc': 'يتبع مظهر جهازك',
      'thLightDesc': 'استخدام المظهر الفاتح دائمًا',
      'thDarkDesc': 'استخدام المظهر الداكن دائمًا',
      'sbResize': 'تغيير حجم الشريط الجانبي',
      'ttThisWeek': 'هذا الأسبوع',
      'ttHint': 'المس خانة زمنية لإضافة نشاط. المس نشاطاً لتعديله.',
      'ttNewSlot': 'نشاط جديد',
      'ttEditSlot': 'تعديل النشاط',
      'ttNewTask': 'مهمة جديدة',
      'ttExisting': 'مهمة موجودة',
      'ttPickTask': 'اختر مهمة',
      'ttNoFree':
          'لا توجد مهام غير مجدولة. أنشئ واحدة في المهام أو استعمل "مهمة جديدة".',
      'ttName': 'الاسم',
      'ttDays': 'الأيام',
      'ttDay': 'اليوم',
      'ttStart': 'البداية',
      'ttEnd': 'النهاية',
      'ttDuration': 'المدة',
      'ttColor': 'اللون',
      'ttDone': 'منجزة',
      'ttUnschedule': 'إزالة من الجدول',
      'ttDeleteTask': 'حذف المهمة',
      'ttErrName': 'أدخل اسماً',
      'ttErrTime': 'يجب أن تكون النهاية بعد البداية (حتى منتصف الليل 00:00).',
      'ttErrTask': 'اختر مهمة',
      'ttErrDay': 'اختر يوماً واحداً على الأقل',
      'ttCopyWeek': 'نسخ هذا الأسبوع إلى الأسبوع التالي',
      'ttCopyConfirm':
          'ستُنسخ كل أنشطة هذا الأسبوع إلى الأسبوع التالي كمهام جديدة.',
      'ttCopied': 'نُسخ {n} نشاطاً',
      'ttNote':
          'النشاط في الجدول مهمة عادية: تظهر أيضاً في قائمة المهام، وتغيير موعدها النهائي أو مدتها المقدّرة هناك ينقلها هنا. الجدول لا يتزامن مع السحابة.',
      'xlMenuTemplate': 'تنزيل قالب Excel',
      'xlSheet': 'الجدول',
      'xlTitle': 'الجدول الأسبوعي',
      'xlHint': 'املأ أنشطتك، ثم احفظ الملف واستورده في FOCUS.',
      'xlTimeHeader': 'الوقت',
      'xlNote1':
          'اكتب اسم النشاط في عمود اليوم. للنشاط الأطول، ادمج الخلايا التي يشغلها وحدّد لها لون خلفية.',
      'xlNote2':
          'لتحديد وقت دقيق، اكتب المدى داخل الخلية: نشاط \u200E08:00\u2013\u200E10:20 (وتصح أيضاً الصيغتان \u200E08:00-10:20 و\u200E08:00 to 10:20). المدى المكتوب يتغلّب دائماً على موضع الخلية.',
      'xlNote3':
          'نشاطان في نصف الساعة نفسه: ضع كل نشاط في خلية فارغة خاصة به في ذلك اليوم، مع مداه الزمني ولونه.',
      'xlNote4':
          'للخلية لون خلفية واحد فقط، لذا لا تضع أنشطة بألوان مختلفة في الخلية نفسها.',
      'xlNote5': 'لا تغيّر عمود الوقت، ولا تُدرج صفوفاً أو أعمدة ولا تحذفها.',
      'xlSaved': 'تم حفظ القالب: {path}',
      'xlSaveFailed': 'تعذّر حفظ قالب Excel.',
      'xlMenuImport': 'استيراد جدول Excel',
      'xlMenuExport': 'تصدير الجدول إلى Excel',
      'xlExported': 'تم تصدير {n} نشاطاً: {path}',
      'xlExportEmpty': 'لا توجد أنشطة في هذا الأسبوع لتصديرها.',
      'xlExportFailed': 'تعذّر تصدير الجدول.',
      'xlExportSkipped': 'تعذّرت كتابة {n} نشاطاً لأنه لا توجد خلية فارغة في ذلك اليوم.',
      'xlExportMoved': 'يشترك {n} نشاطاً في نصف ساعة مع نشاط آخر. لكل منها خلية خاصة مكتوب فيها وقتها الدقيق.',
      'xlImporting': 'جارٍ الاستيراد…',
      'xlImported': 'تم استيراد {n} نشاطاً',
      'xlImportFailed': 'تعذّر الاستيراد. لم يتغيّر شيء.',
      'xlCantReadTitle': 'لا يمكن استيراد هذا الملف',
      'xlOk': 'حسناً',
      'xlCancel': 'إلغاء',
      'xlFail_notAnXlsx': 'هذا ليس ملف Excel بصيغة xlsx.',
      'xlFail_unsupportedFormat':
          'صيغة جدول البيانات هذه غير مدعومة. احفظه كمصنف Excel بصيغة xlsx وبدون كلمة مرور.',
      'xlFail_corruptFile': 'الملف تالف أو غير مكتمل ولا يمكن قراءته.',
      'xlFail_tooLarge': 'الملف كبير جداً للاستيراد.',
      'xlFail_notATimetable':
          'هذا ليس جدولاً أُنشئ من قالب FOCUS: لم يُعثر على عمود الأوقات.',
      'xlFail_weekdayColumns':
          'تعذّر تحديد أعمدة الأيام. استخدم القالب من «تنزيل قالب Excel» وأبقِ أسماء الأيام في الصف 3.',
      'xlPreviewTitle': 'معاينة الاستيراد',
      'xlFile': 'الملف: {name}',
      'xlSummary': 'الأنشطة التي ستُستورد: {n}',
      'xlNoActivities': 'لم يُعثر على أي نشاط في هذا الملف.',
      'xlWeekLabel': 'الاستيراد إلى أسبوع',
      'xlWeekPrev': 'الأسبوع السابق',
      'xlWeekNext': 'الأسبوع التالي',
      'xlExistingInWeek': 'يحتوي هذا الأسبوع بالفعل على {n} نشاطاً.',
      'xlModeAdd': 'الإضافة إليها',
      'xlModeAddHint': 'تبقى الأنشطة الموجودة.',
      'xlModeReplace': 'استبدالها',
      'xlModeReplaceHint': 'تُزال من الجدول وتبقى مهامها في قائمة المهام.',
      'xlReplaceConfirmTitle': 'استبدال هذا الأسبوع؟',
      'xlReplaceConfirmBody':
          'الأنشطة التي ستُزال من جدول هذا الأسبوع: {removed} (وتبقى مهامها في قائمتك). الأنشطة التي ستُستورد: {added}.',
      'xlReplaceConfirmButton': 'استبدال واستيراد',
      'xlConfirm': 'استيراد {n} نشاطاً',
      'xlOverlapsTitle': 'أنشطة متداخلة',
      'xlOverlapsSummary':
          'عدد أزواج الأنشطة المستوردة المتداخلة في الوقت: {n}. ستُستورد كما هي وتُعرض جنباً إلى جنب.',
      'xlOverlapItem': '{day}: {a} ({ta}) يتداخل مع {b} ({tb})',
      'xlOverlapsMore': 'و{n} أخرى',
      'xlConflictExisting':
          'عدد الأنشطة المستوردة التي تتداخل مع أنشطة موجودة في هذا الأسبوع: {n}.',
      'xlConflictIdentical':
          'عدد الأنشطة المستوردة المطابقة لأنشطة موجودة في هذا الأسبوع: {n} (هل استوردت الملف نفسه مرتين؟). اختر «استبدالها» لتجنب التكرار.',
      'xlIssuesTitle': 'للمراجعة ({n})',
      'xlSevError': 'متجاهَل',
      'xlSevWarning': 'تنبيه',
      'xlSevInfo': 'ملاحظة',
      'xlActivitiesTitle': 'الأنشطة',
      'xlTimeWritten': 'الوقت مكتوب في الملف',
      'xlTimeFromCell': 'الوقت من موضع الخلية',
      'xlColorAuto': 'لون تلقائي',
      'xlIssue_missingTimeRows':
          'ينقص الورقة {count} من صفوف الأوقات، ولا يمكن وضع الخلايا الموجودة فيها.',
      'xlIssue_duplicateTimeRows': 'الوقت في {cell} يكرر وقتاً سابقاً وتم تجاهله.',
      'xlIssue_unmappedRow': '{cell} في صف بلا وقت وتم تجاهلها.',
      'xlIssue_headersFromMarker':
          'تعذّرت قراءة أسماء الأيام، فاستُخدم ترتيب الأعمدة المحفوظ في الملف.',
      'xlIssue_mergeAcrossDays': '{cell} تمتد على عدة أيام: تُستورد مرة لكل يوم.',
      'xlIssue_mergeExtendsOutsideGrid':
          '{cell} تمتد خارج الجدول: يُستخدم الجزء الداخلي فقط.',
      'xlIssue_mergeIncludesTimeColumn': '{cell} تشمل عمود الأوقات وتم تجاهلها.',
      'xlIssue_hiddenTextInMerge':
          '{cell} فيها نص مخفي تحت خلية مدمجة ولم يُستورد.',
      'xlIssue_unreadableCell': '{cell} تحتوي خطأً أو قيمة نعم/لا وتم تجاهلها.',
      'xlIssue_dateOrTimeCell':
          '{cell} تحتوي تاريخاً أو وقتاً بدل نص وتم تجاهلها. اكتب اسم النشاط كنص.',
      'xlIssue_missingName': '{cell} لها لون أو وقت لكن بلا اسم نشاط وتم تجاهلها.',
      'xlIssue_invalidTime':
          '{cell}: «{text}» ليس مدى زمنياً صحيحاً ({reason}). تم تجاهل النشاط.',
      'xlIssue_timeWithoutRange':
          '{cell}: «{text}» يحتوي وقتاً بلا وقت نهاية. اكتب مدى مثل \u200E18:00-19:00 لتحديد الوقت؛ واستُخدم موضع الخلية.',
      'xlIssue_timeOutsideCell':
          '{cell}: الوقت المكتوب {text} بعيد عن موضع الخلية. استُخدم الوقت المكتوب.',
      'xlIssue_unsupportedFill':
          '{cell} فيها تعبئة بنقش أو تدرّج: استُوردت بلا لون.',
      'xlIssue_noActivities':
          'لم يُعثر على أي نشاط. اكتب أسماء الأنشطة في أعمدة الأيام في القالب.',
      'xlReason_invalidClock': 'ليس وقتاً حقيقياً',
      'xlReason_outOfDay': 'خارج اليوم',
      'xlReason_notIncreasing':
          'يجب أن تكون النهاية بعد البداية، ولا يمكن لنشاط أن يتجاوز منتصف الليل',
      'ttPickColor': 'اختر لوناً',
      'ttHue': 'درجة اللون',
      'ttSat': 'التشبع',
      'ttBright': 'السطوع',
      'ttSaved': 'الأسماء المحفوظة',
      'ttSavedHint':
          'المس اسماً لتعبئة اسمه ولونه. المس × لنسيانه. تُحفظ الأسماء عند حفظ نشاط له لون.',
    },
    'es': {
      'on': 'ACTIVADO',
      'off': 'DESACTIVADO',
      'strictOnLabel': 'Modo estricto: ACTIVADO',
      'strictOffLabel': 'Modo estricto: DESACTIVADO',
      'strictTapOn': 'Activar el modo estricto',
      'strictTapOff': 'Desactivar el modo estricto',
      'strictLockedNow': 'Bloqueado hasta que termine la sesión de estudio actual.',
      'ttTitle': 'Horario',
      'ttBtn': 'Horario',
      'sbShow': 'Mostrar la barra lateral',
      'sbHide': 'Ocultar',
      'statsTrends': 'Tendencias',
      'thSystemDesc': 'Sigue la apariencia de tu dispositivo',
      'thLightDesc': 'Usar siempre el tema claro',
      'thDarkDesc': 'Usar siempre el tema oscuro',
      'sbResize': 'Cambiar el tamaño de la barra lateral',
      'ttThisWeek': 'Esta semana',
      'ttHint':
          'Toca una franja horaria para añadir una actividad. Toca una actividad para editarla.',
      'ttNewSlot': 'Nueva actividad',
      'ttEditSlot': 'Editar actividad',
      'ttNewTask': 'Nueva tarea',
      'ttExisting': 'Tarea existente',
      'ttPickTask': 'Elegir una tarea',
      'ttNoFree':
          'No hay tareas sin programar. Crea una en Tareas o usa «Nueva tarea».',
      'ttName': 'Nombre',
      'ttDays': 'Días',
      'ttDay': 'Día',
      'ttStart': 'Inicio',
      'ttEnd': 'Fin',
      'ttDuration': 'Duración',
      'ttColor': 'Color',
      'ttDone': 'Completada',
      'ttUnschedule': 'Quitar del horario',
      'ttDeleteTask': 'Eliminar tarea',
      'ttErrName': 'Escribe un nombre',
      'ttErrTime': 'El fin debe ser posterior al inicio (hasta medianoche, 00:00).',
      'ttErrTask': 'Elige una tarea',
      'ttErrDay': 'Elige al menos un día',
      'ttCopyWeek': 'Copiar esta semana a la siguiente',
      'ttCopyConfirm':
          'Todas las actividades de esta semana se copiarán a la siguiente como tareas nuevas.',
      'ttCopied': '{n} actividades copiadas',
      'ttNote':
          'Una actividad del horario es una tarea normal: también aparece en tu lista de tareas, y cambiar allí su fecha límite o su duración estimada la mueve aquí. El horario no se sincroniza con la nube.',
      'xlMenuTemplate': 'Descargar plantilla de Excel',
      'xlSheet': 'Horario',
      'xlTitle': 'Horario semanal',
      'xlHint':
          'Rellena tus actividades, guarda el archivo y luego impórtalo en FOCUS.',
      'xlTimeHeader': 'Hora',
      'xlNote1':
          'Escribe el nombre de una actividad en la columna de un día. Para una actividad más larga, combina las celdas que ocupa y dales un color de fondo.',
      'xlNote2':
          'Para una hora exacta, escribe el rango en la celda: Actividad 08:00–10:20 (también valen 08:00-10:20 y 08:00 to 10:20). Un rango escrito siempre prevalece sobre la posición de la celda.',
      'xlNote3':
          'Dos actividades en la misma media hora: pon cada una en su propia celda libre de ese día, con su rango horario y su color.',
      'xlNote4':
          'Una celda solo tiene un color de fondo, así que nunca pongas actividades de colores distintos en la misma celda.',
      'xlNote5':
          'No cambies la columna de horas ni insertes o elimines filas o columnas.',
      'xlSaved': 'Plantilla guardada: {path}',
      'xlSaveFailed': 'No se pudo guardar la plantilla de Excel.',
      'xlMenuImport': 'Importar horario de Excel',
      'xlMenuExport': 'Exportar horario a Excel',
      'xlExported': '{n} actividades exportadas: {path}',
      'xlExportEmpty': 'Esta semana no tiene actividades que exportar.',
      'xlExportFailed': 'No se pudo exportar el horario.',
      'xlExportSkipped': '{n} actividades no se pudieron escribir porque ese día no queda ninguna celda libre.',
      'xlExportMoved': '{n} actividades comparten media hora con otra. Cada una tiene su propia celda con su hora exacta escrita.',
      'xlImporting': 'Importando…',
      'xlImported': '{n} actividades importadas',
      'xlImportFailed': 'No se pudo importar. No se cambió nada.',
      'xlCantReadTitle': 'Este archivo no se puede importar',
      'xlOk': 'Aceptar',
      'xlCancel': 'Cancelar',
      'xlFail_notAnXlsx': 'No es un archivo de Excel (.xlsx).',
      'xlFail_unsupportedFormat':
          'Este formato de hoja de cálculo no es compatible. Guárdalo como libro de Excel (.xlsx), sin contraseña.',
      'xlFail_corruptFile':
          'El archivo está dañado o incompleto y no se puede leer.',
      'xlFail_tooLarge': 'El archivo es demasiado grande para importarlo.',
      'xlFail_notATimetable':
          'No es un horario creado con la plantilla de FOCUS: no se encontró la columna de horas (00:00–00:30 …).',
      'xlFail_weekdayColumns':
          'No se pudieron identificar las columnas de los días. Usa la plantilla de «Descargar plantilla de Excel» y conserva los nombres de los días en la fila 3.',
      'xlPreviewTitle': 'Vista previa de la importación',
      'xlFile': 'Archivo: {name}',
      'xlSummary': 'Actividades a importar: {n}',
      'xlNoActivities': 'No se encontró ninguna actividad en este archivo.',
      'xlWeekLabel': 'Importar en la semana del',
      'xlWeekPrev': 'Semana anterior',
      'xlWeekNext': 'Semana siguiente',
      'xlExistingInWeek': 'Esta semana ya tiene {n} actividades.',
      'xlModeAdd': 'Añadir a ellas',
      'xlModeAddHint': 'Las actividades que ya están se conservan.',
      'xlModeReplace': 'Reemplazarlas',
      'xlModeReplaceHint':
          'Se quitan del horario. Sus tareas siguen en tu lista de tareas.',
      'xlReplaceConfirmTitle': '¿Reemplazar esta semana?',
      'xlReplaceConfirmBody':
          'Se quitarán {removed} actividades del horario de esta semana (sus tareas siguen en tu lista) y se importarán {added}.',
      'xlReplaceConfirmButton': 'Reemplazar e importar',
      'xlConfirm': 'Importar {n} actividades',
      'xlOverlapsTitle': 'Actividades que se solapan',
      'xlOverlapsSummary':
          '{n} pares de actividades importadas se solapan en el tiempo. Se importan tal cual y se muestran una al lado de otra.',
      'xlOverlapItem': '{day}: {a} ({ta}) se solapa con {b} ({tb})',
      'xlOverlapsMore': 'y {n} más',
      'xlConflictExisting':
          '{n} actividades importadas se solapan con actividades que ya hay esta semana.',
      'xlConflictIdentical':
          '{n} actividades importadas son idénticas a otras que ya hay esta semana (¿importaste el mismo archivo dos veces?). Elige «Reemplazarlas» para evitar duplicados.',
      'xlIssuesTitle': 'Para revisar ({n})',
      'xlSevError': 'Omitida',
      'xlSevWarning': 'Aviso',
      'xlSevInfo': 'Nota',
      'xlActivitiesTitle': 'Actividades',
      'xlTimeWritten': 'hora escrita en el archivo',
      'xlTimeFromCell': 'hora según la posición de la celda',
      'xlColorAuto': 'color automático',
      'xlIssue_missingTimeRows':
          'Faltan {count} filas de horas en la hoja. Las celdas en ellas no se pueden colocar.',
      'xlIssue_duplicateTimeRows':
          'La hora de {cell} repite una anterior y se ignora.',
      'xlIssue_unmappedRow': '{cell} está en una fila sin hora: se omitió.',
      'xlIssue_headersFromMarker':
          'No se pudieron leer los nombres de los días; se usó el orden de columnas guardado en el archivo.',
      'xlIssue_mergeAcrossDays':
          '{cell} abarca varios días: se importa una vez por cada día.',
      'xlIssue_mergeExtendsOutsideGrid':
          '{cell} se sale del horario: solo se usa la parte de dentro.',
      'xlIssue_mergeIncludesTimeColumn':
          '{cell} incluye la columna de horas: se omitió.',
      'xlIssue_hiddenTextInMerge':
          '{cell} tiene texto oculto bajo una celda combinada. No se importó.',
      'xlIssue_unreadableCell':
          '{cell} contiene un error o un valor sí/no: se omitió.',
      'xlIssue_dateOrTimeCell':
          '{cell} contiene una fecha u hora en lugar de texto: se omitió. Escribe el nombre de la actividad como texto.',
      'xlIssue_missingName':
          '{cell} tiene color u hora pero no nombre de actividad: se omitió.',
      'xlIssue_invalidTime':
          '{cell}: «{text}» no es un intervalo horario válido ({reason}). Se omitió la actividad.',
      'xlIssue_timeWithoutRange':
          '{cell}: «{text}» tiene una hora sin hora de fin. Escribe un intervalo como 18:00–19:00 para fijar la hora; se usó la posición de la celda.',
      'xlIssue_timeOutsideCell':
          '{cell}: la hora escrita {text} está muy lejos de su celda. Se usó la hora escrita.',
      'xlIssue_unsupportedFill':
          '{cell} tiene un relleno de trama o degradado: la actividad se importó sin color.',
      'xlIssue_noActivities':
          'No se encontró ninguna actividad. Escribe los nombres de las actividades en las columnas de los días de la plantilla.',
      'xlReason_invalidClock': 'no es una hora real',
      'xlReason_outOfDay': 'fuera de 00:00–24:00',
      'xlReason_notIncreasing':
          'el final debe ser posterior al inicio; una actividad no puede pasar de medianoche',
      'ttPickColor': 'Elegir un color',
      'ttHue': 'Tono',
      'ttSat': 'Saturación',
      'ttBright': 'Brillo',
      'ttSaved': 'Nombres guardados',
      'ttSavedHint':
          'Toca un nombre para rellenar su nombre y su color. Toca × para olvidarlo. Los nombres se guardan al guardar una actividad con color.',
    },
  };
}
