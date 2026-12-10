import 'package:fog_gen_new/utils/navigation.dart';
import 'package:flutter/material.dart';

import '../widgets/open_web_page.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

void showUrlDialog(BuildContext pContext, String url, String title) {
  showDialog(
    context: pContext,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: AppPalette.surfaceMuted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Choose an action for this link:',
                style: TextStyle(fontSize: 14, color: AppPalette.muted),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      // Clipboard.setData(ClipboardData(text: url));
                      CustomNavigation.instance.pop(dialogContext);
                      // SnackBarHelper.showSnackBar(
                      //   pContext,
                      //   'Link copied to clipboard',
                      // );
                    },
                    child: const Text(
                      "Cancel",
                      style: TextStyle(color: AppPalette.ink),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      CustomNavigation.instance.pop(dialogContext);
                      openWebPage(pContext, url);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.ink,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text("Open Link"),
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
