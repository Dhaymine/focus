import 'package:flutter/widgets.dart';

/// Texts for strict mode, app lock, websites, weekly plan, session names
/// (en, fr, ar). Kept outside the ARB files.
class NewStrings {
  NewStrings._(this._m);

  final Map<String, String> _m;

  factory NewStrings.of(BuildContext context) =>
      NewStrings.forCode(Localizations.localeOf(context).languageCode);

  factory NewStrings.forCode(String code) =>
      NewStrings._(_all[code] ?? _all['en']!);

  String t(String key, [Map<String, String> args = const {}]) {
    var s = _m[key] ?? _all['en']![key] ?? key;
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  static const Map<String, Map<String, String>> _all = {
    'en': {
      'save': 'Save',
      'saved': 'Settings saved',
      'discardTitle': 'Discard changes?',
      'discardBody': 'You have unsaved changes.',
      'discard': 'Discard',
      'sessionName': 'Session name',
      'sessionNameHint': 'Empty = "Study"',
      'renameSession': 'Rename session',
      'settingsBtn': 'Settings',
      'hubTitle': 'Focus settings',
      'blockBtn': 'Block apps & sites',
      'strictTitle': 'Strict mode',
      'strictSub': 'No pausing, stopping or skipping while you study',
      'strictEnable': 'Enable strict mode',
      'strictEnableDesc':
          'During a study session you cannot pause, stop, restart or skip the timer. Your blocked apps are locked automatically and the blocking settings cannot be changed.',
      'strictSettings': 'Also lock system Settings (Android)',
      'strictSettingsDesc':
          'Prevents turning off the app lock or the VPN while you study. You cannot open Settings until the study session ends.',
      'strictRunning':
          'Strict mode is running. These options are locked until the study session ends.',
      'strictNote':
          'Strict mode only restricts this app. You can still force-stop FOCUS, restart the phone or uninstall it. During breaks you can stop the timer. Choose a profile with apps and websites first.',
      'strictBanner': 'Strict mode: locked until this study session ends',
      'lockAppsTitle': 'Lock apps while blocking',
      'lockAppsDesc':
          'Blocked apps cannot be opened at all, not only cut from the internet.',
      'lockNeedTitle': 'App lock needs the Accessibility service',
      'lockNeedBody':
          'Turn on "FOCUS app lock" in the Android Accessibility settings. FOCUS only checks which app is in front; it reads no screen content.',
      'lockEnable': 'Open settings',
      'lockReady': 'App lock is on',
      'lockToast': 'This app is locked by FOCUS',
      'winLockNote':
          'On Windows the selected programs are closed automatically every 2 seconds while blocking. FOCUS must stay running, and programs running as administrator cannot be closed.',
      'linuxNote':
          'On Linux, blocked programs are closed automatically every 2 seconds while blocking, and FOCUS must stay running. Closing is the only app blocking on Linux: programs are not cut from the internet. A system password prompt (polkit) appears when website blocking starts or stops.',
      'linuxLockNote':
          'Programs are matched by process name, so Flatpak and Snap apps may not be stopped. Browsers that use Secure DNS (DNS over HTTPS) can bypass website blocking: turn it off in the browser.',
      'linuxAppsHint':
          'Choose the programs to close while blocking. They come from your installed desktop entries.',
      'linuxSitesNote':
          'On Linux the sites are added to /etc/hosts (a system password prompt is shown). The domain and its www version are blocked. A browser using Secure DNS (DNS over HTTPS) can bypass this, so turn that off.',
      'tabApps': 'Apps',
      'tabSites': 'Websites',
      'sitesHint':
          'Type a site address such as youtube.com. The whole site is blocked, whatever the page.',
      'addSite': 'Add',
      'siteInvalid': 'Enter a valid site address, for example youtube.com',
      'noSites': 'No websites yet',
      'sitesCount': '{n} sites',
      'sitesNote':
          'Websites: on Android they are blocked by the local VPN at the DNS level. Only domain names are read on your device and allowed ones are forwarded to 1.1.1.1 or 8.8.8.8; nothing is stored. Browsers or phones using Secure DNS or Private DNS can bypass it, so turn those off. If websites are blocked, apps are stopped by the app lock instead of the VPN (only one VPN can run). On Windows the sites are added to the hosts file (administrator needed); the domain and its www version are blocked.',
      'iosNote':
          'iPhone: websites and apps cannot be blocked from inside FOCUS. Apple only allows it with Screen Time (Family Controls, paid developer account) or a Safari-only extension (needs Xcode). Do it by hand: Settings > Screen Time > Content & Privacy Restrictions > Web Content > Limit Adult Websites > Never Allow (add the sites), and set a Screen Time passcode so you cannot undo it. For apps use Screen Time > App Limits.',
      'planBtn': 'Weekly plan',
      'planTitle': 'Weekly plan',
      'planSub': 'Plan tasks for each day',
      'planAdd': 'Add to plan',
      'planNew': 'New planned item',
      'planEdit': 'Edit planned item',
      'planItemTitle': 'Title',
      'planDays': 'Repeats on',
      'planTime': 'Time (optional)',
      'planNoTime': 'No time',
      'planAuto': 'Move to tasks automatically',
      'planAutoDesc':
          'The task is created on the day itself when the app is open.',
      'planManualDesc': 'You move it yourself with the "Add to tasks" button.',
      'planTransfer': 'Add to tasks',
      'planAdded': 'Added',
      'planNext7': 'Next 7 days',
      'planEmpty': 'Nothing planned yet',
      'planEmptyHint':
          'Add items that repeat on chosen days, then move them to your tasks.',
      'planDeleteQ': 'Delete this planned item?',
      'planEnabled': 'Enabled',
      'planRecurring': 'Planned items',
      'planAutoBadge': 'Auto',
      'planManualBadge': 'Manual',
      'planMoved': 'Added to tasks',
      'planNote':
          'Items repeat every week on the chosen days. Automatic transfer happens when the app is open on that day; days you missed are not created afterwards.',
      'errDays': 'Choose at least one day',
      'errTitle': 'Enter a title',
            'mathTitle': 'Turn off strict mode',
      'mathIntro': 'Solve 3 calculations correctly to turn it off. One mistake starts again with new questions.',
      'mathProgress': 'Question {n} of {total}',
      'mathAnswer': 'Your answer',
      'mathCheck': 'Check',
      'mathWrong': 'Wrong answer. Starting again with new questions.',
      'mathNeeded': 'Turning it off requires solving 3 calculations.',
      'everyDay': 'Every day',
    },
    'fr': {
      'save': 'Enregistrer',
      'saved': 'Réglages enregistrés',
      'discardTitle': 'Abandonner les modifications ?',
      'discardBody': 'Vous avez des modifications non enregistrées.',
      'discard': 'Abandonner',
      'sessionName': 'Nom de la session',
      'sessionNameHint': 'Vide = « Étude »',
      'renameSession': 'Renommer la session',
      'settingsBtn': 'Réglages',
      'hubTitle': 'Réglages du focus',
      'blockBtn': 'Bloquer apps et sites',
      'strictTitle': 'Mode strict',
      'strictSub': 'Ni pause, ni arrêt, ni saut pendant que vous étudiez',
      'strictEnable': 'Activer le mode strict',
      'strictEnableDesc':
          "Pendant une session d'étude, vous ne pouvez ni mettre en pause, ni arrêter, ni recommencer, ni passer le minuteur. Vos applications bloquées sont verrouillées automatiquement et les réglages de blocage sont figés.",
      'strictSettings': 'Verrouiller aussi les Paramètres du système (Android)',
      'strictSettingsDesc':
          "Empêche de désactiver le verrouillage ou le VPN pendant l'étude. Vous ne pourrez pas ouvrir les Paramètres jusqu'à la fin de la session.",
      'strictRunning':
          "Le mode strict est en cours. Ces options sont verrouillées jusqu'à la fin de la session d'étude.",
      'strictNote':
          "Le mode strict ne limite que cette application. Vous pouvez toujours forcer l'arrêt de FOCUS, redémarrer le téléphone ou le désinstaller. Pendant les pauses, vous pouvez arrêter le minuteur. Choisissez d'abord un profil avec applications et sites.",
      'strictBanner':
          "Mode strict : verrouillé jusqu'à la fin de cette session d'étude",
      'lockAppsTitle': 'Verrouiller les applications pendant le blocage',
      'lockAppsDesc':
          "Les applications bloquées ne peuvent plus être ouvertes, pas seulement coupées d'Internet.",
      'lockNeedTitle': "Le verrouillage nécessite le service d'accessibilité",
      'lockNeedBody':
          "Activez « FOCUS app lock » dans les réglages d'accessibilité d'Android. FOCUS vérifie seulement quelle application est au premier plan ; il ne lit aucun contenu de l'écran.",
      'lockEnable': 'Ouvrir les réglages',
      'lockReady': 'Le verrouillage est actif',
      'lockToast': 'Cette application est verrouillée par FOCUS',
      'winLockNote':
          "Sous Windows, les programmes choisis sont fermés automatiquement toutes les 2 secondes pendant le blocage. FOCUS doit rester ouvert, et les programmes lancés en administrateur ne peuvent pas être fermés.",
      'linuxNote':
          'Sous Linux, les programmes bloqués sont fermés automatiquement toutes les 2 secondes pendant le blocage, et FOCUS doit rester ouvert. La fermeture est le seul blocage d\'applications sous Linux : les programmes ne sont pas coupés d\'Internet. Une demande de mot de passe système (polkit) apparaît au début et à la fin du blocage des sites.',
      'linuxLockNote':
          'Les programmes sont reconnus par leur nom de processus : les applications Flatpak et Snap peuvent ne pas être arrêtées. Les navigateurs qui utilisent le DNS sécurisé (DNS over HTTPS) peuvent contourner le blocage des sites : désactivez-le dans le navigateur.',
      'linuxAppsHint':
          'Choisissez les programmes à fermer pendant le blocage. Ils viennent de vos entrées de bureau installées.',
      'linuxSitesNote':
          'Sous Linux, les sites sont ajoutés à /etc/hosts (une demande de mot de passe système s\'affiche). Le domaine et sa version www sont bloqués. Un navigateur avec DNS sécurisé (DNS over HTTPS) peut contourner ce blocage : désactivez-le.',
      'tabApps': 'Applications',
      'tabSites': 'Sites web',
      'sitesHint':
          "Saisissez l'adresse d'un site, par exemple youtube.com. Tout le site est bloqué, quelle que soit la page.",
      'addSite': 'Ajouter',
      'siteInvalid':
          "Saisissez une adresse de site valide, par exemple youtube.com",
      'noSites': 'Aucun site pour le moment',
      'sitesCount': '{n} sites',
      'sitesNote':
          "Sites web : sous Android ils sont bloqués par le VPN local au niveau DNS. Seuls les noms de domaine sont lus sur votre appareil et ceux qui sont autorisés sont transmis à 1.1.1.1 ou 8.8.8.8 ; rien n'est enregistré. Les navigateurs ou téléphones avec DNS sécurisé ou DNS privé peuvent contourner le blocage, désactivez-les. Si des sites sont bloqués, les applications sont arrêtées par le verrouillage et non par le VPN (un seul VPN possible). Sous Windows les sites sont ajoutés au fichier hosts (administrateur requis) ; le domaine et sa version www sont bloqués.",
      'iosNote':
          "iPhone : il est impossible de bloquer sites et applications depuis FOCUS. Apple ne le permet qu'avec Temps d'écran (Family Controls, compte développeur payant) ou une extension réservée à Safari (Xcode requis). Faites-le à la main : Réglages > Temps d'écran > Restrictions de contenu > Contenu web > Limiter les sites pour adultes > Ne jamais autoriser (ajoutez les sites), et définissez un code Temps d'écran pour ne pas pouvoir annuler. Pour les applications : Temps d'écran > Limites d'apps.",
      'planBtn': 'Plan hebdomadaire',
      'planTitle': 'Plan hebdomadaire',
      'planSub': 'Planifiez les tâches de chaque jour',
      'planAdd': 'Ajouter au plan',
      'planNew': 'Nouvel élément planifié',
      'planEdit': "Modifier l'élément planifié",
      'planItemTitle': 'Titre',
      'planDays': 'Se répète les jours',
      'planTime': 'Heure (facultatif)',
      'planNoTime': "Pas d'heure",
      'planAuto': 'Déplacer vers les tâches automatiquement',
      'planAutoDesc':
          "La tâche est créée le jour même, quand l'application est ouverte.",
      'planManualDesc':
          'Vous la déplacez vous-même avec le bouton « Ajouter aux tâches ».',
      'planTransfer': 'Ajouter aux tâches',
      'planAdded': 'Ajouté',
      'planNext7': '7 prochains jours',
      'planEmpty': 'Rien de planifié pour le moment',
      'planEmptyHint':
          'Ajoutez des éléments qui se répètent certains jours, puis déplacez-les vers vos tâches.',
      'planDeleteQ': 'Supprimer cet élément planifié ?',
      'planEnabled': 'Activé',
      'planRecurring': 'Éléments planifiés',
      'planAutoBadge': 'Auto',
      'planManualBadge': 'Manuel',
      'planMoved': 'Ajouté aux tâches',
      'planNote':
          "Les éléments se répètent chaque semaine aux jours choisis. Le transfert automatique a lieu quand l'application est ouverte ce jour-là ; les jours manqués ne sont pas créés après coup.",
      'errDays': 'Choisissez au moins un jour',
      'errTitle': 'Saisissez un titre',
      'mathTitle': 'Désactiver le mode strict',
      'mathIntro': 'Résolvez correctement 3 calculs pour le désactiver. Une erreur et on recommence avec de nouvelles questions.',
      'mathProgress': 'Question {n} sur {total}',
      'mathAnswer': 'Votre réponse',
      'mathCheck': 'Vérifier',
      'mathWrong': 'Mauvaise réponse. On recommence avec de nouvelles questions.',
      'mathNeeded': 'Le désactiver nécessite de résoudre 3 calculs.',
      'everyDay': 'Tous les jours',
    },
    'ar': {
      'save': 'حفظ',
      'saved': 'تم حفظ الإعدادات',
      'discardTitle': 'تجاهل التغييرات؟',
      'discardBody': 'لديك تغييرات غير محفوظة.',
      'discard': 'تجاهل',
      'sessionName': 'اسم الجلسة',
      'sessionNameHint': 'فارغ = "دراسة"',
      'renameSession': 'تغيير اسم الجلسة',
      'settingsBtn': 'إعدادات',
      'hubTitle': 'إعدادات التركيز',
      'blockBtn': 'حظر التطبيقات والمواقع',
      'strictTitle': 'الوضع الصارم',
      'strictSub': 'لا إيقاف مؤقت ولا إنهاء ولا تخطٍّ أثناء الدراسة',
      'strictEnable': 'تفعيل الوضع الصارم',
      'strictEnableDesc':
          'أثناء جلسة الدراسة لا يمكنك الإيقاف المؤقت أو الإنهاء أو الإعادة أو التخطي. تُقفل التطبيقات المحظورة تلقائياً ولا يمكن تغيير إعدادات الحظر.',
      'strictSettings': 'قفل إعدادات النظام أيضاً (Android)',
      'strictSettingsDesc':
          'يمنع إيقاف قفل التطبيقات أو الـ VPN أثناء الدراسة. لن تستطيع فتح الإعدادات حتى تنتهي جلسة الدراسة.',
      'strictRunning':
          'الوضع الصارم يعمل. هذه الخيارات مقفلة حتى تنتهي جلسة الدراسة.',
      'strictNote':
          'الوضع الصارم يقيّد هذا التطبيق فقط. يمكنك إيقاف FOCUS قسرياً أو إعادة تشغيل الهاتف أو حذف التطبيق. وأثناء الاستراحات يمكنك إيقاف المؤقت. اختر أولاً ملفاً فيه تطبيقات ومواقع.',
      'strictBanner': 'الوضع الصارم: مقفل حتى تنتهي هذه الجلسة',
      'lockAppsTitle': 'قفل التطبيقات أثناء الحظر',
      'lockAppsDesc':
          'لا يمكن فتح التطبيقات المحظورة أبداً، وليس فقط قطع الإنترنت عنها.',
      'lockNeedTitle': 'القفل يحتاج خدمة إمكانية الوصول',
      'lockNeedBody':
          'فعّل "FOCUS app lock" من إعدادات إمكانية الوصول في أندرويد. يتحقق FOCUS فقط من التطبيق الظاهر أمامك ولا يقرأ أي محتوى من الشاشة.',
      'lockEnable': 'فتح الإعدادات',
      'lockReady': 'قفل التطبيقات يعمل',
      'lockToast': 'هذا التطبيق مقفل بواسطة FOCUS',
      'winLockNote':
          'على Windows تُغلق البرامج المختارة تلقائياً كل ثانيتين أثناء الحظر. يجب أن يبقى FOCUS مفتوحاً، ولا يمكن إغلاق البرامج التي تعمل كمسؤول.',
      'linuxNote':
          'على Linux تُغلق البرامج المحظورة تلقائيًا كل ثانيتين أثناء الحظر، ويجب أن يبقى FOCUS قيد التشغيل. الإغلاق هو الحظر الوحيد للتطبيقات على Linux: لا يُقطع البرنامج عن الإنترنت. تظهر نافذة كلمة مرور النظام (polkit) عند بدء حظر المواقع أو إيقافه.',
      'linuxLockNote':
          'تُعرَّف البرامج باسم العملية، لذا قد لا تُوقَف تطبيقات Flatpak وSnap. المتصفحات التي تستخدم Secure DNS (DNS over HTTPS) قد تتجاوز حظر المواقع: عطّله في المتصفح.',
      'linuxAppsHint':
          'اختر البرامج التي تُغلق أثناء الحظر. تأتي من مدخلات سطح المكتب المثبّتة لديك.',
      'linuxSitesNote':
          'على Linux تُضاف المواقع إلى /etc/hosts (تظهر نافذة كلمة مرور النظام). يُحظر النطاق ونسخة www منه. المتصفح الذي يستخدم Secure DNS (DNS over HTTPS) قد يتجاوز ذلك، فعطّله.',
      'tabApps': 'التطبيقات',
      'tabSites': 'المواقع',
      'sitesHint':
          'اكتب عنوان موقع مثل youtube.com. يُحظر الموقع كله مهما كانت الصفحة.',
      'addSite': 'إضافة',
      'siteInvalid': 'أدخل عنوان موقع صحيحاً، مثل youtube.com',
      'noSites': 'لا توجد مواقع بعد',
      'sitesCount': '{n} مواقع',
      'sitesNote':
          'المواقع: على Android تُحظر عبر الـ VPN المحلي على مستوى DNS. تُقرأ أسماء النطاقات فقط على جهازك وما هو مسموح يُمرَّر إلى 1.1.1.1 أو 8.8.8.8، ولا يُخزَّن شيء. المتصفحات أو الهواتف التي تستخدم Secure DNS أو Private DNS قد تتجاوز الحظر، فعطّلهما. عند حظر المواقع تُمنع التطبيقات بالقفل بدل الـ VPN (VPN واحد فقط). على Windows تُضاف المواقع إلى ملف hosts (تلزم صلاحية المدير) ويُحظر النطاق ونسخة www منه.',
      'iosNote':
          'iPhone: لا يمكن حظر المواقع أو التطبيقات من داخل FOCUS. تسمح Apple بذلك فقط عبر Screen Time (Family Controls وحساب مطوّر مدفوع) أو امتداد لـ Safari وحده (يحتاج Xcode). افعلها يدوياً: الإعدادات ← مدة استخدام الجهاز ← قيود المحتوى والخصوصية ← محتوى الويب ← تقييد مواقع البالغين ← عدم السماح أبداً (أضف المواقع)، وضع رمز مدة الاستخدام حتى لا تتراجع. وللتطبيقات: مدة استخدام الجهاز ← حدود التطبيقات.',
      'planBtn': 'الخطة الأسبوعية',
      'planTitle': 'الخطة الأسبوعية',
      'planSub': 'خطط لمهام كل يوم',
      'planAdd': 'إضافة إلى الخطة',
      'planNew': 'عنصر مخطَّط جديد',
      'planEdit': 'تعديل العنصر المخطَّط',
      'planItemTitle': 'العنوان',
      'planDays': 'يتكرر في الأيام',
      'planTime': 'الوقت (اختياري)',
      'planNoTime': 'بدون وقت',
      'planAuto': 'النقل إلى المهام تلقائياً',
      'planAutoDesc': 'تُنشأ المهمة في اليوم نفسه عندما يكون التطبيق مفتوحاً.',
      'planManualDesc': 'تنقلها بنفسك بزر "إضافة إلى المهام".',
      'planTransfer': 'إضافة إلى المهام',
      'planAdded': 'تمت الإضافة',
      'planNext7': 'الأيام السبعة القادمة',
      'planEmpty': 'لا شيء مخطَّط بعد',
      'planEmptyHint':
          'أضف عناصر تتكرر في أيام تختارها ثم انقلها إلى مهامك.',
      'planDeleteQ': 'حذف هذا العنصر المخطَّط؟',
      'planEnabled': 'مفعّل',
      'planRecurring': 'العناصر المخطَّطة',
      'planAutoBadge': 'تلقائي',
      'planManualBadge': 'يدوي',
      'planMoved': 'أُضيفت إلى المهام',
      'planNote':
          'تتكرر العناصر كل أسبوع في الأيام المختارة. النقل التلقائي يحدث عندما يكون التطبيق مفتوحاً في ذلك اليوم، ولا تُنشأ المهام للأيام التي فاتتك.',
      'errDays': 'اختر يوماً واحداً على الأقل',
      'errTitle': 'أدخل عنواناً',
      'mathTitle': 'إيقاف الوضع الصارم',
      'mathIntro': 'حُلَّ 3 عمليات حسابية بشكل صحيح لإيقافه. خطأ واحد يعيدك من البداية بأسئلة جديدة.',
      'mathProgress': 'السؤال {n} من {total}',
      'mathAnswer': 'إجابتك',
      'mathCheck': 'تحقق',
      'mathWrong': 'إجابة خاطئة. نبدأ من جديد بأسئلة جديدة.',
      'mathNeeded': 'إيقافه يتطلب حل 3 عمليات حسابية.',
      'everyDay': 'كل يوم',
    },
    'es': {
      'save': 'Guardar',
      'saved': 'Ajustes guardados',
      'discardTitle': '¿Descartar los cambios?',
      'discardBody': 'Tienes cambios sin guardar.',
      'discard': 'Descartar',
      'sessionName': 'Nombre de la sesión',
      'sessionNameHint': 'Vacío = «Estudio»',
      'renameSession': 'Renombrar sesión',
      'settingsBtn': 'Ajustes',
      'hubTitle': 'Ajustes de enfoque',
      'blockBtn': 'Bloquear apps y sitios',
      'strictTitle': 'Modo estricto',
      'strictSub': 'Sin pausar, detener ni saltar mientras estudias',
      'strictEnable': 'Activar el modo estricto',
      'strictEnableDesc':
          'Durante una sesión de estudio no puedes pausar, detener, reiniciar ni saltar el temporizador. Tus apps bloqueadas se bloquean automáticamente y los ajustes de bloqueo no se pueden cambiar.',
      'strictSettings': 'Bloquear también los Ajustes del sistema (Android)',
      'strictSettingsDesc':
          'Impide desactivar el bloqueo de apps o la VPN mientras estudias. No podrás abrir Ajustes hasta que termine la sesión.',
      'strictRunning':
          'El modo estricto está en marcha. Estas opciones están bloqueadas hasta que termine la sesión de estudio.',
      'strictNote':
          'El modo estricto solo limita esta app. Aún puedes forzar el cierre de FOCUS, reiniciar el teléfono o desinstalarla. Durante los descansos puedes detener el temporizador. Elige antes un perfil con apps y sitios.',
      'strictBanner': 'Modo estricto: bloqueado hasta que termine esta sesión',
      'lockAppsTitle': 'Bloquear apps durante el bloqueo',
      'lockAppsDesc':
          'Las apps bloqueadas no se pueden abrir en absoluto, no solo se les corta Internet.',
      'lockNeedTitle': 'El bloqueo necesita el servicio de accesibilidad',
      'lockNeedBody':
          'Activa «FOCUS app lock» en los ajustes de accesibilidad de Android. FOCUS solo comprueba qué app está al frente; no lee ningún contenido de la pantalla.',
      'lockEnable': 'Abrir ajustes',
      'lockReady': 'El bloqueo de apps está activo',
      'lockToast': 'Esta app está bloqueada por FOCUS',
      'winLockNote':
          'En Windows, los programas elegidos se cierran automáticamente cada 2 segundos durante el bloqueo. FOCUS debe seguir abierto y los programas ejecutados como administrador no se pueden cerrar.',
      'linuxNote':
          'En Linux, los programas bloqueados se cierran automáticamente cada 2 segundos mientras dura el bloqueo, y FOCUS debe seguir abierto. Cerrar es el único bloqueo de aplicaciones en Linux: los programas no se cortan de Internet. Aparece una solicitud de contraseña del sistema (polkit) cuando empieza o termina el bloqueo de sitios web.',
      'linuxLockNote':
          'Los programas se reconocen por el nombre del proceso, así que las aplicaciones Flatpak y Snap pueden no detenerse. Los navegadores con DNS seguro (DNS over HTTPS) pueden eludir el bloqueo de sitios: desactívalo en el navegador.',
      'linuxAppsHint':
          'Elige los programas que se cerrarán durante el bloqueo. Vienen de tus entradas de escritorio instaladas.',
      'linuxSitesNote':
          'En Linux los sitios se añaden a /etc/hosts (se muestra una solicitud de contraseña del sistema). Se bloquea el dominio y su versión www. Un navegador con DNS seguro (DNS over HTTPS) puede eludirlo, así que desactívalo.',
      'tabApps': 'Apps',
      'tabSites': 'Sitios web',
      'sitesHint':
          'Escribe la dirección de un sitio, como youtube.com. Se bloquea todo el sitio, sea cual sea la página.',
      'addSite': 'Añadir',
      'siteInvalid': 'Escribe una dirección válida, por ejemplo youtube.com',
      'noSites': 'Aún no hay sitios',
      'sitesCount': '{n} sitios',
      'sitesNote':
          'Sitios web: en Android los bloquea la VPN local a nivel de DNS. Solo se leen nombres de dominio en tu dispositivo y los permitidos se reenvían a 1.1.1.1 o 8.8.8.8; no se guarda nada. Los navegadores o teléfonos con DNS seguro o DNS privado pueden eludirlo, desactívalos. Si hay sitios bloqueados, las apps las detiene el bloqueo de apps y no la VPN (solo puede funcionar una VPN). En Windows los sitios se añaden al archivo hosts (requiere administrador); se bloquea el dominio y su versión www.',
      'iosNote':
          'iPhone: no se pueden bloquear sitios ni apps desde FOCUS. Apple solo lo permite con Tiempo en pantalla (Family Controls, cuenta de desarrollador de pago) o una extensión solo para Safari (requiere Xcode). Hazlo a mano: Ajustes > Tiempo en pantalla > Restricciones de contenido y privacidad > Contenido web > Limitar sitios para adultos > Nunca permitir (añade los sitios) y pon un código de Tiempo en pantalla para no poder deshacerlo. Para apps: Tiempo en pantalla > Límites de apps.',
      'errDays': 'Elige al menos un día',
      'errTitle': 'Escribe un título',
      'everyDay': 'Todos los días',
      'mathTitle': 'Desactivar el modo estricto',
      'mathIntro':
          'Resuelve 3 cálculos correctamente para desactivarlo. Un error y se empieza de nuevo con preguntas nuevas.',
      'mathProgress': 'Pregunta {n} de {total}',
      'mathAnswer': 'Tu respuesta',
      'mathCheck': 'Comprobar',
      'mathWrong': 'Respuesta incorrecta. Empezamos de nuevo con preguntas nuevas.',
      'mathNeeded': 'Desactivarlo requiere resolver 3 cálculos.',
    },
  };
}
