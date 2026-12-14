import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/presentation/cubit/panel/panel_cubit.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:go_router/go_router.dart';

import '../../utils/responsive.dart';
import '../dialog/progress.dart';
import '../widgets/app_bar.dart';
import '../widgets/contact_item.dart';

class VendorProfilePage extends ConsumerStatefulWidget {
  const VendorProfilePage({super.key});

  @override
  ConsumerState<VendorProfilePage> createState() => _VendorProfilePageState();
}

class _VendorProfilePageState extends ConsumerState<VendorProfilePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(vendorProvider.notifier).loadCached();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final spacingBwtView = Responsive.spacingBwtView(context);
    final vendorState = ref.watch(vendorProvider);
    final vendor = vendorState.vendor;

    return Scaffold(
      backgroundColor: AppPalette.page,
      appBar: const CustomAppBar(
        isDash: false,
        pageName: 'Vendor Profile',
        isFilter: false,
        isProfile: false,
      ),
      body: !vendorState.hasLoaded
          ? const StateView.loading()
          : vendor == null
          ? const StateView.empty(
              icon: Icons.storefront_outlined,
              title: 'No vendor added',
              message: 'Vendor details will appear here once added.',
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  buildContactItem(
                    context,
                    icon: Icons.person,
                    text: vendor.vendor_name,
                  ),
                  const Divider(),
                  buildContactItem(
                    context,
                    icon: Icons.phone,
                    text: vendor.vendor_mobile,
                  ),
                  const Divider(),
                  buildContactItem(
                    context,
                    icon: Icons.email,
                    text: vendor.vendor_email,
                  ),
                  const Divider(),
                  buildContactItem(
                    context,
                    icon: Icons.location_on,
                    text: vendor.vendor_address,
                  ),
                ],
              ),
            ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: spacingBwtView),
        child: SafeArea(
          minimum: EdgeInsets.fromLTRB(
            spacingBwtView * 2,
            0,
            spacingBwtView * 2,
            spacingBwtView,
          ),
          child: AppButton.primary(
            label: 'Delete Vendor',
            onPressed: () {
              final currentVendor = ref.read(vendorProvider).vendor;
              if (currentVendor != null && context.mounted) {
                _confirmDelete(context, currentVendor.vendor_mobile);
              }
            },
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, String vendorMobile) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteVendorDialog(vendorMobile: vendorMobile),
    );
  }
}

class _DeleteVendorDialog extends ConsumerStatefulWidget {
  const _DeleteVendorDialog({required this.vendorMobile});

  final String vendorMobile;

  @override
  ConsumerState<_DeleteVendorDialog> createState() =>
      _DeleteVendorDialogState();
}

class _DeleteVendorDialogState extends ConsumerState<_DeleteVendorDialog> {
  String? _errorMessage;

  Future<void> _handlingDelete() async {
    final panelCubit = context.read<PanelCubit>();
    await Future.delayed(const Duration(seconds: 1));
    await ref.read(authProvider.notifier).logout();
    panelCubit.resetState();
    ref.read(panelsProvider.notifier).reset();
    await ref.read(vendorProvider.notifier).clear();
    if (!mounted) return;
    Navigator.pop(context);
    context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final spacing = Responsive.spacingBwtView(context);
    final fontSize = Responsive.fontSize(context);

    ref.listen<VendorViewState>(vendorProvider, (prev, next) async {
      final wasLoading = prev?.isLoading == true;
      if (!wasLoading && next.isLoading) {
        ProgressDialog.show(context);
        return;
      }
      if (wasLoading && !next.isLoading) {
        await ProgressDialog.dismiss(context);
      }

      if (prev?.eventSeq == next.eventSeq) return;
      if (!mounted) return;

      if (next.event == VendorEvent.deleteSuccess) {
        setState(() {
          _errorMessage = 'Deleted successfully!';
        });
        await _handlingDelete();
      } else if (next.event == VendorEvent.deleteFailure) {
        setState(() => _errorMessage = next.message);
      }
    });

    return Dialog(
      insetPadding: EdgeInsets.all(spacing * 3),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(spacing),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: spacing * 2,
          vertical: spacing,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Confirmation',
              style: AppText.heading.copyWith(fontSize: fontSize * 1.3),
            ),
            SizedBox(height: spacing),
            Text(
              "Are you sure you want to delete Vendor's profile?\nThis action cannot be undone.",
              style: AppText.bodyStrong.copyWith(
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: spacing),
            if (_errorMessage != null && _errorMessage!.isNotEmpty)
              Align(
                alignment: Alignment.center,
                child: Padding(
                  padding: EdgeInsets.only(top: spacing / 2),
                  child: Text(
                    _errorMessage!,
                    style: AppText.body.copyWith(
                      color: AppPalette.danger,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            SizedBox(height: spacing * 1.5),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: AppText.body),
                ),
                SizedBox(width: spacing),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: AppPalette.ink,
                  ),
                  onPressed: () {
                    setState(() => _errorMessage = null);
                    ref
                        .read(vendorProvider.notifier)
                        .deleteVendor(mobile: widget.vendorMobile);
                  },
                  child: Text(
                    'DELETE',
                    style: AppText.body.copyWith(
                      color: Colors.white,
                      fontSize: fontSize,
                    ),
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
