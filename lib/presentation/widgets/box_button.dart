import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

class GridOption {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  GridOption({required this.title, required this.icon, required this.onTap});
}

class GridBox extends StatelessWidget {
  final GridOption option;
  const GridBox({super.key, required this.option});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.tokens.surface,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      shadowColor: AppPalette.shadow,
      child: InkWell(
        onTap: option.onTap,
        borderRadius: BorderRadius.circular(12),
        splashColor: context.tokens.ink.withValues(alpha: 0.2),
        highlightColor: context.tokens.ink.withValues(alpha: 0.1),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: context.tokens.border, width: 1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(option.icon, size: 40, color: context.tokens.ink),
              const SizedBox(height: 12),
              Text(
                option.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: context.tokens.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
