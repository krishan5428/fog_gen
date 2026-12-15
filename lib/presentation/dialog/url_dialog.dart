import 'package:flutter/material.dart';

import '../widgets/open_web_page.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

void showUrlDialog(BuildContext pContext, String url, String title) {
  showDialog(
    context: pContext,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: dialogContext.tokens.surfaceMuted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.title),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Choose an action for this link:',
                style: AppText.body.copyWith(color: dialogContext.tokens.muted),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      // Clipboard.setData(ClipboardData(text: url));
                      Navigator.pop(dialogContext);
                      // ToastHelper.show(
                      //   pContext,
                      //   'Link copied to clipboard',
                      // );
                    },
                    child: const Text("Cancel", style: AppText.body),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      openWebPage(pContext, url);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dialogContext.tokens.ink,
                      foregroundColor: dialogContext.tokens.onInk,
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
