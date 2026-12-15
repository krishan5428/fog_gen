import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// Small capital label above a group of fields or cards, with an optional
/// [action] on the right (e.g. an "Edit" text button).
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title.toUpperCase(),
                style: AppText.caption.copyWith(
                  color: t.muted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
