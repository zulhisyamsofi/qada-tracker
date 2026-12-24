import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'localization.dart';
import 'ui/app_theme.dart';
import 'ui/glass.dart';

/// What the app promises, where its data goes, and who owns it.
///
/// Keep the privacy section in step with PRIVACY.md.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const sections = [
    (
      'Please note',
      [
        'Qada Tracker is provided as it is. There is no promise that it is accurate, always available, or free of errors, and you use it at your own risk.',
        'Qada counts depend on what you enter, and counts worked out from dates are estimates. Prayer times can be wrong or out of date, so check them with your local mosque or e-Solat.',
        'Records can be lost, so export a backup regularly.',
        'The app does not give religious or medical advice. For questions about your own prayers, ask a qualified religious teacher.',
        'As far as the law allows, the developer is not responsible for any loss that comes from using the app. Nothing here takes away rights that the law gives you.',
      ],
    ),
    (
      'Prayer times',
      [
        'Prayer times come from the WaktuSolat API, which uses JAKIM timetables. Qada Tracker is an independent app. It is not affiliated with or endorsed by JAKIM or WaktuSolat.',
      ],
    ),
    (
      'Privacy',
      [
        'Your prayer records, qada, period dates, settings, and chosen place are kept on this device. The app has no account, ads, or analytics, and the developer cannot see your records.',
        'To find prayer times, the app sends the coordinates of your chosen place to WaktuSolat, which can also see your IP address. Your device location is used only if you ask for it, and is rounded to about 100 metres. Your records are never sent to it.',
        if (kIsWeb)
          'GitHub hosts this web app and can see your IP address. Clearing the site data in your browser deletes your records.'
        else
          'When phone backup is on, Android also saves your records to your Google account. Uninstalling the app deletes them from this phone, but a copy may stay in that account.',
        'Exported backups are not encrypted. They can include your period dates and place, so keep them private.',
        'For questions about privacy, contact Hisyam Sofi at github.com/zulhisyamsofi. The full privacy notice is at github.com/zulhisyamsofi/qada-tracker, in PRIVACY.md.',
      ],
    ),
    (
      'Copyright',
      [
        '© 2026 Hisyam Sofi. All rights reserved. Fonts and other parts made by others keep their own licenses.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mint = MintPalette.of(context);
    return GlassBackdrop(
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 4,
          toolbarHeight: 64,
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
            style: IconButton.styleFrom(side: BorderSide.none),
            icon: const BackButtonIcon(),
          ),
          title: Text(
            tr(context, 'About'),
            style: TextStyle(
              fontSize: mint == null ? 23 : 28,
              fontWeight: FontWeight.w800,
              letterSpacing: mint == null ? -.4 : -1,
            ),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SelectionArea(
              child: ListView(
                key: const ValueKey('about-page'),
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  for (final (title, paragraphs) in sections) ...[
                    Semantics(
                      header: true,
                      child: Text(
                        tr(context, title),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    for (final paragraph in paragraphs)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          tr(context, paragraph),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 15,
                            height: 1.45,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                  ],
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const ValueKey('open-licenses'),
                      onPressed: () => showLicensePage(
                        context: context,
                        applicationName: 'Qada Tracker',
                      ),
                      icon: const Icon(Icons.description_outlined),
                      label: Text(tr(context, 'View licenses')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
