import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

Widget buildContactItem(
  BuildContext context, {
  required IconData icon,
  required String text,
  String? label,
  VoidCallback? onTap,
  IconData trailingIcon = Icons.edit_outlined,
  Key? itemKey,
}) {
  final t = context.tokens;
  final content = Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: 14,
    ),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: t.surfaceMuted,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Icon(icon, color: t.inkSoft, size: 18),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label != null) ...[
                Text(label, style: AppText.caption.copyWith(color: t.muted)),
                const SizedBox(height: 2),
              ],
              Text(
                text,
                style: AppText.bodyStrong.copyWith(
                  color: t.ink,
                  fontSize: 14.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (onTap != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Icon(trailingIcon, size: 17, color: t.muted),
        ],
      ],
    ),
  );
  if (onTap == null) return content;
  return InkWell(key: itemKey, onTap: onTap, child: content);
}
