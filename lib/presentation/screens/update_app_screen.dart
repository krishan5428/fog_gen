import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/core/update/app_update_checker.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/utils/app_info.dart';
import 'package:fog_gen_new/utils/snackbar_helper.dart';
import 'package:url_launcher/url_launcher.dart';

/// Blocking screen shown when the server's `min_version` is higher than the
/// installed app version (UI-3.4). Cannot be dismissed with the back button.
class UpdateAppScreen extends StatefulWidget {
  const UpdateAppScreen({
    super.key,
    this.launchStoreOverride,
    this.recheckOverride,
  });

  final Future<bool> Function(Uri uri)? launchStoreOverride;
  final Future<bool> Function()? recheckOverride;

  @override
  State<UpdateAppScreen> createState() => _UpdateAppScreenState();
}

class _UpdateAppScreenState extends State<UpdateAppScreen> {
  bool _checking = false;

  String _storeUrl() {
    final cfg = AppUpdateChecker.instance.config;
    final isApple =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    if (isApple) {
      final ios = cfg?.iosUrl ?? '';
      if (ios.isNotEmpty) return ios;
      return 'https://apps.apple.com/app/fogshield';
    }
    final android = cfg?.androidUrl ?? '';
    if (android.isNotEmpty) return android;
    return 'https://play.google.com/store/apps/details?id=com.securico.fog_gen_new';
  }

  String _installedVersion() {
    try {
      return AppInfo.instance.version;
    } catch (_) {
      return '';
    }
  }

  Future<void> _openStore() async {
    final uri = Uri.tryParse(_storeUrl());
    if (uri == null) {
      if (mounted) {
        SnackBarHelper.showSnackBar(context, 'Store link is unavailable.');
      }
      return;
    }
    try {
      final launcher = widget.launchStoreOverride;
      final ok = launcher != null
          ? await launcher(uri)
          : await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        SnackBarHelper.showSnackBar(
          context,
          'Could not open app store. Please update FogSHIELD manually.',
        );
      }
    } catch (_) {
      if (mounted) {
        SnackBarHelper.showSnackBar(
          context,
          'Could not open app store. Please update FogSHIELD manually.',
        );
      }
    }
  }

  Future<void> _recheck() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final stillRequired = widget.recheckOverride != null
          ? await widget.recheckOverride!()
          : await AppUpdateChecker.instance.check();
      if (mounted && stillRequired) {
        SnackBarHelper.showSnackBar(
          context,
          'Update is still required before continuing.',
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = AppUpdateChecker.instance.config;
    final installed = _installedVersion();
    final minVersion = cfg?.minVersion ?? '';
    final message =
        cfg?.message ?? 'A newer version of FogSHIELD is required to continue.';

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppPalette.page,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppPalette.warningTint,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        child: const Icon(
                          Icons.system_update_rounded,
                          size: 32,
                          color: AppPalette.warning,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Update Required',
                      textAlign: TextAlign.center,
                      style: AppText.heading,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(color: AppPalette.muted),
                    ),
                    if (installed.isNotEmpty || minVersion.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.surfaceMuted,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: AppPalette.border),
                        ),
                        child: Text(
                          [
                            if (installed.isNotEmpty) 'Installed: $installed',
                            if (minVersion.isNotEmpty) 'Required: $minVersion+',
                          ].join('   •   '),
                          textAlign: TextAlign.center,
                          style: AppText.small.copyWith(
                            color: AppPalette.inkSoft,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    AppButton.primary(
                      key: const ValueKey('update-now-button'),
                      label: 'Update Now',
                      icon: Icons.open_in_new_rounded,
                      onPressed: _openStore,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButton.secondary(
                      key: const ValueKey('update-recheck-button'),
                      label: 'Check Again',
                      loading: _checking,
                      onPressed: _recheck,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
