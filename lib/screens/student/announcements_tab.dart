import 'package:flutter/material.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../services/announcement_repository.dart';

class AnnouncementsTab extends StatefulWidget {
  const AnnouncementsTab({super.key});

  @override
  State<AnnouncementsTab> createState() => _AnnouncementsTabState();
}

class _AnnouncementsTabState extends State<AnnouncementsTab> {
  // Created once: rebuilds never re-subscribe to Firestore.
  late Stream<List<Announcement>> _stream =
      AnnouncementRepository.instance.watch();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settingsController,
      builder: (context, _) {
        final c = settingsController;
        return RefreshIndicator(
          color: AppColors.brand,
          onRefresh: () async {
            AnnouncementRepository.instance.retry();
            setState(() => _stream = AnnouncementRepository.instance.watch());
          },
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(c.tr('ann_title'),
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(c.tr('ann_subtitle'),
                  style:
                      const TextStyle(fontSize: 13, color: AppColors.greyText)),
              const SizedBox(height: 24),
              StreamBuilder<List<Announcement>>(
                stream: _stream,
                initialData: AnnouncementRepository.instance.latest,
                builder: (context, snapshot) {
                  if (snapshot.hasError && !snapshot.hasData) {
                    return _messageCard(Icons.cloud_off_outlined,
                        c.tr('ann_unavailable'), c.tr('ann_unavailable_body'));
                  }
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                          child: CircularProgressIndicator(
                              color: AppColors.brand)),
                    );
                  }
                  final list = snapshot.data!;
                  if (list.isEmpty) {
                    return _messageCard(Icons.campaign_outlined,
                        c.tr('ann_empty'), c.tr('ann_empty_body'));
                  }
                  final seen = settingsController.lastSeenAnnouncementMs;
                  return Column(children: [
                    for (final a in list) _announcement(a, a.createdAtMs > seen),
                  ]);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _messageCard(IconData icon, String title, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: [
        Icon(icon, color: AppColors.brand, size: 32),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(message,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 13, color: AppColors.greyText, height: 1.5)),
      ]),
    );
  }

  String _date(DateTime? d) {
    if (d == null) return settingsController.tr('ann_recent');
    final local = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  Widget _announcement(Announcement a, bool isNew) {
    final c = settingsController;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: a.isImportant
              ? AppColors.brand.withValues(alpha: 0.25)
              : AppColors.border,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: a.isImportant ? AppColors.lightRed : const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              a.isImportant
                  ? Icons.warning_amber_rounded
                  : Icons.campaign_outlined,
              color: AppColors.brand,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text(_date(a.createdAt),
                  style:
                      const TextStyle(fontSize: 12, color: AppColors.greyText)),
            ]),
          ),
          if (a.isImportant || isNew)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: a.isImportant ? AppColors.lightRed : AppColors.greenSurface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                a.isImportant ? c.tr('ann_important') : c.tr('ann_new'),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: a.isImportant ? AppColors.brand : AppColors.green,
                ),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        SelectableText(a.message,
            style: const TextStyle(
                fontSize: 13, color: AppColors.greyText, height: 1.5)),
      ]),
    );
  }
}
