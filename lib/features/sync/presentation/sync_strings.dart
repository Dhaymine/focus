import 'package:flutter/widgets.dart';

/// Texts of the sync screen (en, fr, ar). Kept outside the ARB files for now.
class SyncStrings {
  SyncStrings._(this._m);

  final Map<String, String> _m;

  factory SyncStrings.of(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return SyncStrings._(_all[lang] ?? _all['en']!);
  }

  String t(String key, [Map<String, String> args = const {}]) {
    var s = _m[key] ?? _all['en']![key] ?? key;
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  static const Map<String, Map<String, String>> _all = {
    'en': {
      'title': 'Cloud sync & backup',
      'subtitle': 'Backup file, restore and optional sync',
      'intro':
          'Optional. Your data stays on this device unless you connect your own Supabase project. Nothing is sent anywhere until you do.',
      'serverTitle': 'Your Supabase project',
      'serverHelp':
          '1. Create a free project at supabase.com.\n2. Open the SQL Editor and run the file supabase/schema.sql from this repository.\n3. In Authentication settings you may turn off "Confirm email" for a simpler sign-up.\n4. Copy the Project URL and the anon public key from Project Settings > API.',
      'url': 'Project URL',
      'anon': 'Anon public key',
      'saveServer': 'Save',
      'changeServer': 'Remove server settings',
      'accountTitle': 'Account',
      'email': 'Email',
      'password': 'Password',
      'signIn': 'Sign in',
      'createAccount': 'Create account',
      'signOut': 'Sign out',
      'signedInAs': 'Signed in as {email}',
      'syncNow': 'Sync now',
      'syncing': 'Syncing…',
      'lastSync': 'Last sync: {time}',
      'never': 'Never synced',
      'auto': 'Automatic sync',
      'autoDesc':
          'Syncs when the app opens, returns to the foreground, and every 5 minutes',
      'syncOk': 'Done. Received {pulled}, sent {pushed}.',
      'confirmEmail':
          'Account created. Check your email to confirm it, then sign in.',
      'errUrl': 'Enter a valid https:// project URL.',
      'errFields': 'Fill in all fields.',
      'errSecure': 'Could not save the settings securely on this device.',
      'errSync': 'Sync failed',
      'errAuth': 'Sign-in failed',
      'backupTitle': 'Backup file',
      'backupDesc':
          'Export tasks, events, study history and timer settings to a file, or merge a backup file into this device.',
      'export': 'Export backup',
      'import': 'Import backup',
      'exported': 'Backup saved.',
      'errBackup': 'Backup failed',
      'restored':
          'Backup merged: {n} items updated. Restart the app to apply restored settings.',
      'errRestoreInvalid': 'This is not a valid FOCUS backup file.',
      'privacy':
          'Data is sent only to the Supabase project you configure, and row-level security keeps each account private. Sound files, photos and app-blocking lists are not synced.',
      'reminderNote':
          'Task reminders and event notifications are scheduled on the device where you edit the item. Items received from another device do not get notifications.',
    },
    'fr': {
      'title': 'Synchronisation et sauvegarde',
      'subtitle': 'Fichier de sauvegarde, restauration et synchronisation optionnelle',
      'intro':
          "Optionnel. Vos données restent sur cet appareil tant que vous ne connectez pas votre propre projet Supabase. Rien n'est envoyé avant cela.",
      'serverTitle': 'Votre projet Supabase',
      'serverHelp':
          "1. Créez un projet gratuit sur supabase.com.\n2. Ouvrez l'éditeur SQL et exécutez le fichier supabase/schema.sql de ce dépôt.\n3. Dans les réglages d'authentification, vous pouvez désactiver « Confirm email » pour simplifier l'inscription.\n4. Copiez l'URL du projet et la clé anon publique depuis Project Settings > API.",
      'url': 'URL du projet',
      'anon': 'Clé anon publique',
      'saveServer': 'Enregistrer',
      'changeServer': 'Supprimer les réglages du serveur',
      'accountTitle': 'Compte',
      'email': 'E-mail',
      'password': 'Mot de passe',
      'signIn': 'Se connecter',
      'createAccount': 'Créer un compte',
      'signOut': 'Se déconnecter',
      'signedInAs': 'Connecté : {email}',
      'syncNow': 'Synchroniser maintenant',
      'syncing': 'Synchronisation…',
      'lastSync': 'Dernière synchro : {time}',
      'never': 'Jamais synchronisé',
      'auto': 'Synchronisation automatique',
      'autoDesc':
          "Synchronise à l'ouverture, au retour au premier plan et toutes les 5 minutes",
      'syncOk': 'Terminé. Reçu {pulled}, envoyé {pushed}.',
      'confirmEmail':
          'Compte créé. Confirmez-le par e-mail, puis connectez-vous.',
      'errUrl': 'Saisissez une URL de projet https:// valide.',
      'errFields': 'Remplissez tous les champs.',
      'errSecure':
          "Impossible d'enregistrer les réglages de façon sécurisée sur cet appareil.",
      'errSync': 'Échec de la synchronisation',
      'errAuth': 'Échec de la connexion',
      'backupTitle': 'Fichier de sauvegarde',
      'backupDesc':
          "Exportez les tâches, événements, historique d'étude et réglages du minuteur dans un fichier, ou fusionnez un fichier de sauvegarde sur cet appareil.",
      'export': 'Exporter une sauvegarde',
      'import': 'Importer une sauvegarde',
      'exported': 'Sauvegarde enregistrée.',
      'errBackup': 'Échec de la sauvegarde',
      'restored':
          "Sauvegarde fusionnée : {n} éléments mis à jour. Redémarrez l'application pour appliquer les réglages restaurés.",
      'errRestoreInvalid':
          "Ce fichier n'est pas une sauvegarde FOCUS valide.",
      'privacy':
          "Les données sont envoyées uniquement au projet Supabase que vous configurez, et la sécurité par ligne garde chaque compte privé. Les fichiers audio, photos et listes de blocage ne sont pas synchronisés.",
      'reminderNote':
          "Les rappels de tâches et notifications d'événements sont programmés sur l'appareil où vous modifiez l'élément. Les éléments reçus d'un autre appareil n'ont pas de notification.",
    },
    'ar': {
      'title': 'المزامنة والنسخ الاحتياطي',
      'subtitle': 'ملف نسخة احتياطية واستعادة ومزامنة اختيارية',
      'intro':
          'اختياري. تبقى بياناتك على هذا الجهاز ما لم تربط مشروع Supabase الخاص بك. لا يُرسَل أي شيء قبل ذلك.',
      'serverTitle': 'مشروع Supabase الخاص بك',
      'serverHelp':
          '1. أنشئ مشروعاً مجانياً في supabase.com.\n2. افتح محرر SQL ونفّذ الملف supabase/schema.sql من هذا المستودع.\n3. في إعدادات Authentication يمكنك إيقاف "Confirm email" لتبسيط إنشاء الحساب.\n4. انسخ Project URL والمفتاح anon public من Project Settings > API.',
      'url': 'رابط المشروع',
      'anon': 'مفتاح anon العام',
      'saveServer': 'حفظ',
      'changeServer': 'إزالة إعدادات الخادم',
      'accountTitle': 'الحساب',
      'email': 'البريد الإلكتروني',
      'password': 'كلمة المرور',
      'signIn': 'تسجيل الدخول',
      'createAccount': 'إنشاء حساب',
      'signOut': 'تسجيل الخروج',
      'signedInAs': 'مسجّل الدخول: {email}',
      'syncNow': 'زامن الآن',
      'syncing': 'جارٍ المزامنة…',
      'lastSync': 'آخر مزامنة: {time}',
      'never': 'لم تتم المزامنة بعد',
      'auto': 'المزامنة التلقائية',
      'autoDesc':
          'تزامن عند فتح التطبيق وعند العودة إليه وكل 5 دقائق',
      'syncOk': 'تمّت. استُلم {pulled} وأُرسل {pushed}.',
      'confirmEmail':
          'أُنشئ الحساب. أكّده من بريدك الإلكتروني ثم سجّل الدخول.',
      'errUrl': 'أدخل رابط مشروع صحيحاً يبدأ بـ https://',
      'errFields': 'املأ كل الحقول.',
      'errSecure': 'تعذّر حفظ الإعدادات بشكل آمن على هذا الجهاز.',
      'errSync': 'فشلت المزامنة',
      'errAuth': 'فشل تسجيل الدخول',
      'backupTitle': 'ملف النسخة الاحتياطية',
      'backupDesc':
          'صدّر المهام والأحداث وسجل الدراسة وإعدادات المؤقت إلى ملف، أو ادمج ملف نسخة احتياطية في هذا الجهاز.',
      'export': 'تصدير نسخة احتياطية',
      'import': 'استيراد نسخة احتياطية',
      'exported': 'تم حفظ النسخة الاحتياطية.',
      'errBackup': 'فشل النسخ الاحتياطي',
      'restored':
          'تم دمج النسخة: حُدّث {n} عنصراً. أعد تشغيل التطبيق لتطبيق الإعدادات المستعادة.',
      'errRestoreInvalid': 'هذا ليس ملف نسخة احتياطية صالحاً لـ FOCUS.',
      'privacy':
          'تُرسَل البيانات فقط إلى مشروع Supabase الذي تضبطه، وتحافظ سياسات الأمان على مستوى الصفوف على خصوصية كل حساب. ملفات الصوت والصور وقوائم حظر التطبيقات لا تُزامَن.',
      'reminderNote':
          'تذكيرات المهام وإشعارات الأحداث تُجدوَل على الجهاز الذي تعدّل عليه العنصر. العناصر المستلمة من جهاز آخر لا تحصل على إشعارات.',
    },
    'es': {
      'title': 'Sincronización y copia de seguridad',
      'subtitle': 'Archivo de copia, restauración y sincronización opcional',
      'intro':
          'Opcional. Tus datos permanecen en este dispositivo salvo que conectes tu propio proyecto de Supabase. No se envía nada antes.',
      'serverTitle': 'Tu proyecto de Supabase',
      'serverHelp':
          '1. Crea un proyecto gratuito en supabase.com.\n2. Abre el editor SQL y ejecuta el archivo supabase/schema.sql de este repositorio.\n3. En los ajustes de Authentication puedes desactivar «Confirm email» para simplificar el registro.\n4. Copia la Project URL y la clave anon public desde Project Settings > API.',
      'url': 'URL del proyecto',
      'anon': 'Clave anon pública',
      'saveServer': 'Guardar',
      'changeServer': 'Quitar ajustes del servidor',
      'accountTitle': 'Cuenta',
      'email': 'Correo electrónico',
      'password': 'Contraseña',
      'signIn': 'Iniciar sesión',
      'createAccount': 'Crear cuenta',
      'signOut': 'Cerrar sesión',
      'signedInAs': 'Sesión iniciada como {email}',
      'syncNow': 'Sincronizar ahora',
      'syncing': 'Sincronizando…',
      'lastSync': 'Última sincronización: {time}',
      'never': 'Nunca sincronizado',
      'auto': 'Sincronización automática',
      'autoDesc':
          'Sincroniza al abrir la app, al volver al primer plano y cada 5 minutos',
      'syncOk': 'Hecho. Recibidos {pulled}, enviados {pushed}.',
      'confirmEmail':
          'Cuenta creada. Confírmala desde tu correo y luego inicia sesión.',
      'errUrl': 'Escribe una URL de proyecto https:// válida.',
      'errFields': 'Rellena todos los campos.',
      'errSecure': 'No se pudieron guardar los ajustes de forma segura en este dispositivo.',
      'errSync': 'Error de sincronización',
      'errAuth': 'Error al iniciar sesión',
      'backupTitle': 'Archivo de copia de seguridad',
      'backupDesc':
          'Exporta tareas, eventos, historial de estudio y ajustes del temporizador a un archivo, o combina un archivo de copia en este dispositivo.',
      'export': 'Exportar copia',
      'import': 'Importar copia',
      'exported': 'Copia guardada.',
      'errBackup': 'Error en la copia de seguridad',
      'restored':
          'Copia combinada: {n} elementos actualizados. Reinicia la app para aplicar los ajustes restaurados.',
      'errRestoreInvalid': 'Este no es un archivo de copia de FOCUS válido.',
      'privacy':
          'Los datos se envían solo al proyecto de Supabase que configures, y la seguridad a nivel de fila mantiene privada cada cuenta. Los archivos de sonido, fotos y listas de bloqueo no se sincronizan.',
      'reminderNote':
          'Los recordatorios de tareas y las notificaciones de eventos se programan en el dispositivo donde editas el elemento. Los elementos recibidos de otro dispositivo no tienen notificaciones.',
    },
  };
}
