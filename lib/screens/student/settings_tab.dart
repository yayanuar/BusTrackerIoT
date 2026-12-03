import 'package:app_settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';

/// TODO: replace with the official support address before release.
const String supportEmail = 'ADD_OFFICIAL_SUPPORT_EMAIL_HERE';
bool get _hasSupportEmail => supportEmail.contains('@');

Future<String?> loadAppVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version}+${info.buildNumber}';
  } catch (_) {
    return null;
  }
}

Future<bool> composeSupportEmail(
    {required String subject, required String body}) async {
  if (!_hasSupportEmail) return false;
  final uri = Uri(
    scheme: 'mailto',
    path: supportEmail,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  try {
    return await launchUrl(uri);
  } catch (_) {
    return false;
  }
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

// ------------------------------------------------------------ building blocks

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.titleKey, required this.builder});
  final String titleKey;
  final List<Widget> Function(BuildContext) builder;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: settingsController,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: Text(settingsController.tr(titleKey))),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            for (final w in builder(context))
              Padding(padding: const EdgeInsets.only(bottom: 12), child: w),
          ]),
        ),
      );
}

class SettingsCard extends StatelessWidget {
  const SettingsCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.symmetric(vertical: 4)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: AppColors.card(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: .25)),
        ),
        child: Padding(padding: padding, child: child),
      );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: .7,
                color: AppColors.subtext(context))),
      );
}

class SettingsNavTile extends StatelessWidget {
  const SettingsNavTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.trailing = const Icon(Icons.chevron_right),
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.accentSurface(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.accent(context)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: trailing,
        onTap: onTap,
      );
}

class InfoNote extends StatelessWidget {
  const InfoNote(this.text, {super.key, this.icon = Icons.info_outline});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.accentSurface(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: AppColors.accent(context), size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
        ]),
      );
}

// --------------------------------------------------------------- main tab

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: settingsController,
        builder: (context, _) {
          final c = settingsController;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(c.tr('settings'),
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SettingsCard(
              child: Column(children: [
                SettingsNavTile(
                  icon: Icons.notifications_outlined,
                  title: c.tr('notifications'),
                  subtitle: c.tr('notifications_sub'),
                  onTap: () => _push(context, const NotificationSettingsPage()),
                ),
                SettingsNavTile(
                  icon: Icons.language,
                  title: c.tr('language'),
                  subtitle: c.tr('lang_name_${c.languageCode}'),
                  onTap: () => _push(context, const LanguageSettingsPage()),
                ),
                SettingsNavTile(
                  icon: Icons.palette_outlined,
                  title: c.tr('appearance'),
                  subtitle: c.tr('light_mode'),
                  onTap: () => _push(context, const AppearanceSettingsPage()),
                ),
                SettingsNavTile(
                  icon: Icons.lock_outline,
                  title: c.tr('privacy_security'),
                  subtitle: c.tr('privacy_security_sub'),
                  onTap: () => _push(context, const PrivacySecurityPage()),
                ),
                SettingsNavTile(
                  icon: Icons.help_outline,
                  title: c.tr('help_support'),
                  subtitle: c.tr('help_support_sub'),
                  onTap: () => _push(context, const HelpSupportPage()),
                ),
              ]),
            ),
          ]);
        },
      );
}

// ---------------------------------------------------------------- pages

class NotificationSettingsPage extends StatelessWidget {
  const NotificationSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(
        titleKey: 'notifications',
        builder: (context) => [
          SettingsCard(
            child: SwitchListTile(
              title: Text(settingsController.tr('announcement_alerts')),
              subtitle: Text(settingsController.tr('announcement_alerts_sub')),
              value: settingsController.announcementAlerts,
              onChanged: settingsController.setAnnouncementAlerts,
            ),
          ),
          InfoNote(settingsController.tr('notifications_note')),
        ],
      );
}

class LanguageSettingsPage extends StatelessWidget {
  const LanguageSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(
        titleKey: 'language',
        builder: (context) => [
          InfoNote(settingsController.tr('choose_language')),
          for (final code in AppStrings.supported)
            SettingsCard(
              child: ListTile(
                title: Text(settingsController.tr('lang_name_$code')),
                trailing: settingsController.languageCode == code
                    ? const Icon(Icons.check_circle, color: AppColors.brand)
                    : const Icon(Icons.circle_outlined),
                onTap: () => settingsController.setLanguage(code),
              ),
            ),
        ],
      );
}

class AppearanceSettingsPage extends StatelessWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(
        titleKey: 'appearance',
        builder: (context) => [
          SettingsCard(
            child: ListTile(
              leading:
                  const Icon(Icons.light_mode_outlined, color: AppColors.brand),
              title: Text(settingsController.tr('light_mode')),
              subtitle: Text(settingsController.tr('light_mode_sub')),
              trailing: const Icon(Icons.check_circle, color: AppColors.brand),
            ),
          ),
        ],
      );
}

class PrivacySecurityPage extends StatelessWidget {
  const PrivacySecurityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    return SettingsPage(
      titleKey: 'privacy_security',
      builder: (context) => [
        SettingsCard(
          child: SettingsNavTile(
            icon: Icons.policy_outlined,
            title: c.tr('privacy_policy'),
            subtitle: c.tr('privacy_policy_sub'),
            onTap: () => _push(context, const PrivacyPolicyPage()),
          ),
        ),
        SettingsCard(
          child: ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: Text(c.tr('location_permission')),
            subtitle: Text(c.tr('location_text')),
            trailing: const Icon(Icons.open_in_new),
            onTap: () async {
              try {
                await AppSettings.openAppSettings();
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(c.tr('open_settings_failed'))));
                }
              }
            },
          ),
        ),
        SettingsCard(
          child: ListTile(
            leading: const Icon(Icons.storage_outlined),
            title: Text(c.tr('data_privacy')),
            subtitle: Text([
              c.tr('data_item_prefs'),
              c.tr('data_item_location'),
              c.tr('data_item_bus'),
              c.tr('data_item_account'),
            ].join('\n\n')),
          ),
        ),
        SettingsCard(
          child: ListTile(
            leading: const Icon(Icons.restart_alt),
            title: Text(c.tr('clear_prefs')),
            subtitle: Text(c.tr('clear_prefs_sub')),
            onTap: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(c.tr('clear_confirm_title')),
                  content: Text(c.tr('clear_confirm_body')),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(c.tr('cancel'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(c.tr('reset'))),
                  ],
                ),
              );
              if (yes == true) {
                await c.reset();
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(c.tr('clear_done'))));
                }
              }
            },
          ),
        ),
        FutureBuilder<String?>(
          future: loadAppVersion(),
          builder: (context, snapshot) => SettingsCard(
            child: ListTile(
              leading: const Icon(Icons.directions_bus_outlined),
              title: Text(c.tr('about_app')),
              subtitle: Text('${c.tr('app_name')}\n'
                  '${c.tr('version')}: ${snapshot.data ?? c.tr('version_unavailable')}\n'
                  '${c.tr('about_desc')}'),
            ),
          ),
        ),
      ],
    );
  }
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(
        titleKey: 'privacy_policy',
        builder: (context) => [
          InfoNote(settingsController.tr('draft_banner'),
              icon: Icons.warning_amber_outlined),
          for (var i = 1; i <= 5; i++)
            SettingsCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(settingsController.tr('pol_s${i}_t'),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(settingsController.tr('pol_s${i}_b')),
                ],
              ),
            ),
        ],
      );
}

// ----------------------------------------------------------------- help

class HelpSupportPage extends StatelessWidget {
  const HelpSupportPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    return SettingsPage(
      titleKey: 'help_support',
      builder: (context) => [
        SettingsCard(
          child: Column(children: [
            SettingsNavTile(
              icon: Icons.menu_book_outlined,
              title: c.tr('how_to_use'),
              subtitle: c.tr('how_to_use_sub'),
              onTap: () => _push(context, const HowToUsePage()),
            ),
            SettingsNavTile(
              icon: Icons.quiz_outlined,
              title: c.tr('faq'),
              subtitle: c.tr('faq_sub'),
              onTap: () => _push(context, const FaqPage()),
            ),
            SettingsNavTile(
              icon: Icons.bug_report_outlined,
              title: c.tr('report_problem'),
              subtitle: c.tr('report_problem_sub'),
              onTap: () => _push(context, const ReportProblemPage()),
            ),
            SettingsNavTile(
              icon: Icons.support_agent_outlined,
              title: c.tr('contact_support'),
              subtitle: c.tr('contact_support_sub'),
              onTap: () => _push(context, const ContactSupportPage()),
            ),
          ]),
        ),
      ],
    );
  }
}

class HowToUsePage extends StatelessWidget {
  const HowToUsePage({super.key});

  static const List<IconData> _icons = [
    Icons.search,
    Icons.map_outlined,
    Icons.calendar_month_outlined,
    Icons.tune,
  ];

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    return SettingsPage(
      titleKey: 'how_to_use',
      builder: (context) => [
        for (var i = 0; i < _icons.length; i++)
          SettingsCard(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.accentSurface(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icons[i], color: AppColors.accent(context)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i + 1}. ${c.tr('step${i + 1}_t')}',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(c.tr('step${i + 1}_b'),
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.subtext(context))),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}

class FaqPage extends StatelessWidget {
  const FaqPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    return SettingsPage(
      titleKey: 'faq',
      builder: (context) => [
        for (var i = 1; i <= 6; i++)
          SettingsCard(
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                iconColor: AppColors.accent(context),
                title: Text(c.tr('faq_q$i'),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                children: [
                  Text(c.tr('faq_a$i'),
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.subtext(context))),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class ReportProblemPage extends StatelessWidget {
  const ReportProblemPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(
        titleKey: 'report_problem',
        builder: (context) => [
          InfoNote(settingsController.tr('report_intro')),
          const _ReportForm(),
        ],
      );
}

class _ReportForm extends StatefulWidget {
  const _ReportForm();

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  static const List<String> _categoryKeys = [
    'cat_wrong_info',
    'cat_schedule',
    'cat_map',
    'cat_notif',
    'cat_bug',
    'cat_other',
  ];

  final _formKey = GlobalKey<FormState>();
  final _descController = TextEditingController();
  final _contactController = TextEditingController();
  String _category = _categoryKeys.first;
  bool _sending = false;

  @override
  void dispose() {
    _descController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    final c = settingsController;
    final version = await loadAppVersion() ?? 'unknown';
    final categoryLabel = AppStrings.get('en', _category);
    final contact = _contactController.text.trim();
    final body = 'Category: $categoryLabel\n\n'
        '${_descController.text.trim()}\n\n'
        '---\n'
        'Reply email: ${contact.isEmpty ? 'not provided' : contact}\n'
        'App version: $version\n'
        'Platform: ${defaultTargetPlatform.name}\n'
        'App language: ${c.languageCode}';
    final subject = 'UPM Smart Bus problem report: $categoryLabel';
    final opened = await composeSupportEmail(subject: subject, body: body);
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: '$subject\n\n$body'));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_hasSupportEmail
              ? '${c.tr('no_email_app')} $supportEmail.'
              : c.tr('support_not_configured')),
        ));
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  InputDecoration _decoration({String? hint}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.borderOf(context)),
    );
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppColors.card(context),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    return Form(
      key: _formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionLabel(c.tr('report_category')),
        DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          decoration: _decoration(),
          items: [
            for (final key in _categoryKeys)
              DropdownMenuItem(value: key, child: Text(c.tr(key))),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _category = v);
          },
        ),
        SectionLabel(c.tr('report_desc')),
        TextFormField(
          controller: _descController,
          minLines: 4,
          maxLines: 8,
          maxLength: 1000,
          decoration: _decoration(hint: c.tr('report_desc_hint')),
          validator: (v) => v == null || v.trim().length < 10
              ? c.tr('report_desc_short')
              : null,
        ),
        SectionLabel(c.tr('report_contact')),
        TextFormField(
          controller: _contactController,
          keyboardType: TextInputType.emailAddress,
          maxLength: 120,
          decoration: _decoration(),
          validator: (v) {
            final t = v?.trim() ?? '';
            if (t.isEmpty) return null;
            return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)
                ? null
                : c.tr('invalid_email');
          },
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            onPressed: _sending ? null : _submit,
            icon: const Icon(Icons.send_outlined, size: 18),
            label: Text(c.tr('report_send')),
          ),
        ),
      ]),
    );
  }
}

class ContactSupportPage extends StatelessWidget {
  const ContactSupportPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    return SettingsPage(
      titleKey: 'contact_support',
      builder: (context) => [
        InfoNote(c.tr('contact_intro'), icon: Icons.support_agent_outlined),
        if (!_hasSupportEmail)
          InfoNote(c.tr('support_not_configured'),
              icon: Icons.warning_amber_outlined)
        else
          SettingsCard(
            child: Column(children: [
              SettingsNavTile(
                icon: Icons.email_outlined,
                title: c.tr('email_support'),
                subtitle: supportEmail,
                onTap: () =>
                    composeSupportEmail(subject: c.tr('support_subject'), body: ''),
              ),
              SettingsNavTile(
                icon: Icons.copy_outlined,
                title: c.tr('copy_email'),
                subtitle: supportEmail,
                onTap: () async {
                  await Clipboard.setData(const ClipboardData(text: supportEmail));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(c.tr('email_copied'))));
                  }
                },
              ),
            ]),
          ),
      ],
    );
  }
}
