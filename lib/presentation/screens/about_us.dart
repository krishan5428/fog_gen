import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/app_bar.dart';

class AboutUsPage extends StatelessWidget {
  const AboutUsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.page,
      appBar: const CustomAppBar(pageName: 'About Us', isFilter: false),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              color: t.infoTint,
              borderColor: t.info.withValues(alpha: 0.25),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.touch_app_outlined, size: 17, color: t.info),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'All mobile numbers and emails are Clickable!',
                      style: AppText.small.copyWith(
                        color: t.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SectionHeader('North & East Tech Support'),
            _SupportGroup(
              items: const [
                SupportItem(icon: Icons.call_outlined, text: '+91-9315400064'),
                SupportItem(icon: Icons.phone_outlined, text: '012-94270000'),
                SupportItem(icon: Icons.call_outlined, text: '+91-98117 80118'),
              ],
            ),
            const SectionHeader('West Tech Support'),
            _SupportGroup(
              items: const [
                SupportItem(icon: Icons.call_outlined, text: '+91-9833422307'),
                SupportItem(icon: Icons.call_outlined, text: '+91-8287811494'),
                SupportItem(icon: Icons.call_outlined, text: '+91-9999705491'),
              ],
            ),
            const SectionHeader('South Tech Support'),
            _SupportGroup(
              items: const [
                SupportItem(icon: Icons.call_outlined, text: '+91-7827969966'),
                SupportItem(icon: Icons.call_outlined, text: '+91-8124211311'),
              ],
            ),
            const SectionHeader('Pre-Sales Support'),
            _SupportGroup(
              items: const [
                SupportItem(icon: Icons.call_outlined, text: '+91-98735 75711'),
              ],
            ),
            const SectionHeader('Service and Support Escalation'),
            _SupportGroup(
              items: const [
                SupportItem(
                  icon: Icons.email_outlined,
                  text: 'support@securicoelectronics.com',
                ),
                SupportItem(
                  icon: Icons.email_outlined,
                  text: 'info@securicoelectronics.com',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportGroup extends StatelessWidget {
  const _SupportGroup({required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 60, color: t.border),
            items[i],
          ],
        ],
      ),
    );
  }
}

class SupportItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const SupportItem({required this.icon, required this.text, super.key});

  Future<void> _handleTap(BuildContext context) async {
    String url;
    if (text.contains('@')) {
      url = 'mailto:$text';
    } else {
      final cleanedNumber = text.replaceAll(RegExp(r'[^\d+]'), '');
      url = 'tel:$cleanedNumber';
    }

    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(uri);
      if (!launched && context.mounted) {
        ToastHelper.show(context, 'Could not open $text');
      }
    } catch (_) {
      if (context.mounted) {
        ToastHelper.show(context, 'Could not open $text');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: () => _handleTap(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 13,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(icon, color: t.inkSoft, size: 17),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                text,
                style: AppText.bodyStrong.copyWith(color: t.ink),
              ),
            ),
            Icon(Icons.open_in_new_rounded, size: 16, color: t.muted),
          ],
        ),
      ),
    );
  }
}
