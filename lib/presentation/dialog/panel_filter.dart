import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

/// What the user picked in the filter sheet. `site == null` means all sites;
/// `type` is 'ALL', 'SR1' (IP / GSM) or '4GCOM' (4G).
class PanelFilterChoice {
  const PanelFilterChoice({this.site, this.type = 'ALL'});

  final String? site;
  final String type;

  bool get isActive => site != null || type != 'ALL';
}

/// Opens the Home filter as a bottom sheet. Returns the new choice on
/// Apply / Reset, or null when the sheet is closed without a choice.
Future<PanelFilterChoice?> showPanelFilterSheet(
  BuildContext context, {
  required List<String> sites,
  required bool showType,
  PanelFilterChoice current = const PanelFilterChoice(),
}) {
  return showModalBottomSheet<PanelFilterChoice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.tokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
    ),
    builder: (_) =>
        PanelFilterSheet(sites: sites, showType: showType, current: current),
  );
}

class PanelFilterSheet extends StatefulWidget {
  const PanelFilterSheet({
    super.key,
    required this.sites,
    required this.showType,
    this.current = const PanelFilterChoice(),
  });

  final List<String> sites;
  final bool showType;
  final PanelFilterChoice current;

  @override
  State<PanelFilterSheet> createState() => _PanelFilterSheetState();
}

class _PanelFilterSheetState extends State<PanelFilterSheet> {
  late String? _site = widget.current.site;
  late String _type = widget.current.type;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final showSites = widget.sites.length > 1;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: AppSpacing.sm),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: t.borderStrong,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                'Filter panels',
                style: AppText.heading.copyWith(fontSize: 18, color: t.ink),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                children: [
                  if (widget.showType) ...[
                    _label(context, 'CONNECTION'),
                    SegmentedButton<String>(
                      key: const ValueKey('filter-type'),
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'ALL', label: Text('All')),
                        ButtonSegment(value: 'SR1', label: Text('IP / GSM')),
                        ButtonSegment(value: '4GCOM', label: Text('4G')),
                      ],
                      selected: {_type},
                      onSelectionChanged: (s) =>
                          setState(() => _type = s.first),
                      style: SegmentedButton.styleFrom(
                        backgroundColor: t.surface,
                        foregroundColor: t.inkSoft,
                        selectedBackgroundColor: t.ink,
                        selectedForegroundColor: t.onInk,
                        side: BorderSide(color: t.borderStrong),
                        textStyle: AppText.small.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  if (showSites) ...[
                    _label(context, 'SITE'),
                    _siteRow(context, null, 'All sites'),
                    for (final site in widget.sites) ...[
                      Divider(
                        key: ValueKey('filter-divider-$site'),
                        height: 1,
                        indent: 4,
                        color: t.border,
                      ),
                      _siteRow(context, site, site),
                    ],
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton.secondary(
                      key: const ValueKey('filter-reset'),
                      label: 'Reset',
                      onPressed: () =>
                          Navigator.of(context).pop(const PanelFilterChoice()),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: AppButton.primary(
                      key: const ValueKey('filter-apply'),
                      label: 'Apply',
                      onPressed: () => Navigator.of(
                        context,
                      ).pop(PanelFilterChoice(site: _site, type: _type)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(
      text,
      style: AppText.caption.copyWith(
        color: context.tokens.muted,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    ),
  );

  Widget _siteRow(BuildContext context, String? site, String label) {
    final t = context.tokens;
    final selected = _site == site;
    return InkWell(
      key: ValueKey('filter-site-${site ?? 'all'}'),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => setState(() => _site = site),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(
                  color: t.ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected ? t.ink : t.muted,
            ),
          ],
        ),
      ),
    );
  }
}
