import 'package:flutter/widgets.dart';

/// Texts for the timetable and the strict-mode toggle (en, fr, ar).
class UiStrings {
  UiStrings._(this._m);

  final Map<String, String> _m;

  factory UiStrings.of(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return UiStrings._(_all[lang] ?? _all['en']!);
  }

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
      'ttErrTime': 'The end must be after the start (up to 24:00).',
      'ttErrTask': 'Choose a task',
      'ttErrDay': 'Choose at least one day',
      'ttCopyWeek': 'Copy this week to next week',
      'ttCopyConfirm':
          'Every activity of this week will be copied to the next week as new tasks.',
      'ttCopied': '{n} activities copied',
      'ttNote':
          'An activity in the timetable is a normal task: it also appears in your task list, and changing its deadline or estimated time there moves it here. The timetable is not synced to the cloud.',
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
      'ttErrTime': 'La fin doit être après le début (jusqu\'à 24:00).',
      'ttErrTask': 'Choisissez une tâche',
      'ttErrDay': 'Choisissez au moins un jour',
      'ttCopyWeek': 'Copier cette semaine vers la suivante',
      'ttCopyConfirm':
          'Toutes les activités de cette semaine seront copiées vers la semaine suivante comme nouvelles tâches.',
      'ttCopied': '{n} activités copiées',
      'ttNote':
          "Une activité de l'emploi du temps est une tâche normale : elle apparaît aussi dans votre liste de tâches, et modifier sa date limite ou sa durée estimée là-bas la déplace ici. L'emploi du temps n'est pas synchronisé dans le cloud.",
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
      'ttThisWeek': 'هذا الأسبوع',
      'ttHint': 'المس خانة زمنية لإضافة نشاط. المس نشاطاً لتعديله.',
      'ttNewSlot': 'نشاط جديد',
      'ttEditSlot': 'تعديل النشاط',
      'ttNewTask': 'مهمة جديدة',
      'ttExisting': 'مهمة موجودة',
      'ttPickTask': 'اختر مهمة',
      'ttNoFree': 'لا توجد مهام غير مجدولة. أنشئ واحدة في المهام أو استعمل "مهمة جديدة".',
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
      'ttErrTime': 'يجب أن تكون النهاية بعد البداية (حتى 24:00).',
      'ttErrTask': 'اختر مهمة',
      'ttErrDay': 'اختر يوماً واحداً على الأقل',
      'ttCopyWeek': 'نسخ هذا الأسبوع إلى الأسبوع التالي',
      'ttCopyConfirm':
          'ستُنسخ كل أنشطة هذا الأسبوع إلى الأسبوع التالي كمهام جديدة.',
      'ttCopied': 'نُسخ {n} نشاطاً',
      'ttNote':
          'النشاط في الجدول مهمة عادية: تظهر أيضاً في قائمة المهام، وتغيير موعدها النهائي أو مدتها المقدّرة هناك ينقلها هنا. الجدول لا يتزامن مع السحابة.',
    },
  };
}
