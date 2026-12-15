import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

Future<bool?> showConfirmationDialog({
  required BuildContext context,
  String title = "Confirmation",
  required String message,
  String confirmText = "YES",
  String cancelText = "NO",
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      return Dialog(
        backgroundColor: context.tokens.surfaceMuted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.heading),
              const SizedBox(height: AppSpacing.md),
              Text(message, style: AppText.body),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop(false);
                    },
                    child: Text(cancelText, style: AppText.body),
                  ),
                  Flexible(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            25,
                          ), // corner radius here
                        ),
                        backgroundColor: context.tokens.ink,
                        foregroundColor: context.tokens.onInk,
                      ),
                      child: Text(confirmText),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
