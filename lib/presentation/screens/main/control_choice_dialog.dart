import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// The SR1 dashboard's two-choice dialog (UI-4.3): a title, a message,
/// Cancel and one dark action button. Used for "already connected" and
/// the inactivity warning.
class ControlChoiceDialog extends StatelessWidget {
  const ControlChoiceDialog({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;

  /// Runs after the dialog has closed itself.
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppPalette.surfaceMuted,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(message, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    "Cancel",
                    style: TextStyle(color: AppPalette.ink),
                  ),
                ),
                Flexible(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                      backgroundColor: AppPalette.ink,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(actionLabel),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onAction();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
