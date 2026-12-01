import 'package:flutter/widgets.dart';

/// Texts for the About card and the "erase all data" flow (en, fr, ar).
class ExtraStrings {
  ExtraStrings._(this._m);

  final Map<String, String> _m;

  factory ExtraStrings.of(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return ExtraStrings._(_all[lang] ?? _all['en']!);
  }

  String t(String key, [Map<String, String> args = const {}]) {
    var s = _m[key] ?? _all['en']![key] ?? key;
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  static const Map<String, Map<String, String>> _all = {
    'en': {
      'aboutTitle': 'About',
      'devBy': 'Developed by Dhaymine',
      'version': 'Version {v}',
      'dataTitle': 'Data',
      'resetDesc':
          'Deletes every task, event, study session, statistic, setting and blocking profile on this device and returns FOCUS to its first-launch state.',
      'resetButton': 'Erase all data…',
      'warn1Title': 'Erase all data?',
      'warn1Body':
          'This will permanently delete all your tasks, countdowns, study history, statistics, settings, imported sounds, photos and blocking profiles from this device.\n\nThis action is irreversible and cannot be undone.',
      'continue': 'Continue',
      'warn2Title': 'Last warning',
      'warn2Body':
          'Everything will be erased immediately and can never be recovered. If you might need your data, export a backup file first.\n\nAre you absolutely sure?',
      'eraseNow': 'Erase everything',
      'resetBusy': 'Erasing…',
      'resetDone':
          'All data erased. FOCUS is back to its first-launch state. Data stored in your Supabase project was not deleted.',
      'resetFailed': 'Erasing failed: {e}',
    },
    'fr': {
      'aboutTitle': 'À propos',
      'devBy': 'Développé par Dhaymine',
      'version': 'Version {v}',
      'dataTitle': 'Données',
      'resetDesc':
          "Supprime toutes les tâches, événements, sessions d'étude, statistiques, réglages et profils de blocage de cet appareil et remet FOCUS dans son état initial.",
      'resetButton': 'Effacer toutes les données…',
      'warn1Title': 'Effacer toutes les données ?',
      'warn1Body':
          "Cela supprimera définitivement vos tâches, échéances, historique d'étude, statistiques, réglages, sons importés, photos et profils de blocage de cet appareil.\n\nCette action est irréversible et ne peut pas être annulée.",
      'continue': 'Continuer',
      'warn2Title': 'Dernier avertissement',
      'warn2Body':
          "Tout sera effacé immédiatement et ne pourra jamais être récupéré. Si vous pourriez avoir besoin de vos données, exportez d'abord un fichier de sauvegarde.\n\nÊtes-vous absolument sûr ?",
      'eraseNow': 'Tout effacer',
      'resetBusy': 'Effacement…',
      'resetDone':
          "Toutes les données ont été effacées. FOCUS est revenu à son état initial. Les données de votre projet Supabase n'ont pas été supprimées.",
      'resetFailed': "Échec de l'effacement : {e}",
    },
    'ar': {
      'aboutTitle': 'حول التطبيق',
      'devBy': 'تطوير: Dhaymine',
      'version': 'الإصدار {v}',
      'dataTitle': 'البيانات',
      'resetDesc':
          'يحذف كل المهام والأحداث وجلسات الدراسة والإحصائيات والإعدادات وملفات الحظر من هذا الجهاز، ويعيد FOCUS إلى حالته الأولى.',
      'resetButton': 'مسح كل البيانات…',
      'warn1Title': 'مسح كل البيانات؟',
      'warn1Body':
          'سيتم حذف كل مهامك وأحداثك وسجل دراستك وإحصائياتك وإعداداتك والأصوات والصور المستوردة وملفات الحظر من هذا الجهاز نهائياً.\n\nهذه العملية لا رجعة فيها ولا يمكن التراجع عنها.',
      'continue': 'متابعة',
      'warn2Title': 'تحذير أخير',
      'warn2Body':
          'سيُمسح كل شيء فوراً ولن يمكن استرجاعه أبداً. إن كنت قد تحتاج بياناتك فصدّر ملف نسخة احتياطية أولاً.\n\nهل أنت متأكد تماماً؟',
      'eraseNow': 'امسح كل شيء',
      'resetBusy': 'جارٍ المسح…',
      'resetDone':
          'تم مسح كل البيانات وعاد FOCUS إلى حالته الأولى. البيانات المخزّنة في مشروع Supabase الخاص بك لم تُحذف.',
      'resetFailed': 'فشل المسح: {e}',
    },
    'es': {
      'aboutTitle': 'Acerca de',
      'devBy': 'Desarrollado por Dhaymine',
      'version': 'Versión {v}',
      'dataTitle': 'Datos',
      'resetDesc':
          'Elimina todas las tareas, eventos, sesiones de estudio, estadísticas, ajustes y perfiles de bloqueo de este dispositivo y devuelve FOCUS a su estado inicial.',
      'resetButton': 'Borrar todos los datos…',
      'warn1Title': '¿Borrar todos los datos?',
      'warn1Body':
          'Esto eliminará de forma permanente tus tareas, cuentas atrás, historial de estudio, estadísticas, ajustes, sonidos importados, fotos y perfiles de bloqueo de este dispositivo.\n\nEsta acción es irreversible y no se puede deshacer.',
      'continue': 'Continuar',
      'warn2Title': 'Última advertencia',
      'warn2Body':
          'Todo se borrará de inmediato y no se podrá recuperar jamás. Si puedes necesitar tus datos, exporta antes un archivo de copia de seguridad.\n\n¿Estás completamente seguro?',
      'eraseNow': 'Borrar todo',
      'resetBusy': 'Borrando…',
      'resetDone':
          'Todos los datos se han borrado. FOCUS ha vuelto a su estado inicial. Los datos de tu proyecto de Supabase no se han eliminado.',
      'resetFailed': 'Error al borrar: {e}',
    },
  };
}
