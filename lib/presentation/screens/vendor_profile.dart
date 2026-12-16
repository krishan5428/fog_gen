import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../utils/responsive.dart';
import '../dialog/progress.dart';
import '../widgets/app_bar.dart';
import '../widgets/contact_item.dart';
import 'add_vendor.dart';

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

    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.page,
      appBar: const CustomAppBar(
        pageName: 'Vendor Profile',
        isFilter: false,
        isProfile: false,
      ),
      body: !vendorState.hasLoaded
          ? const StateView.loading()
          : vendor == null
          ? StateView.empty(
              key: const ValueKey('vendor-empty'),
              icon: Icons.storefront_outlined,
              title: 'No vendor added',
              message: 'Add your installer or service partner.',
              actionLabel: 'Add vendor',
              onAction: () => Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const AddVendorPage()),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader('Vendor Details'),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        buildContactItem(
                          context,
                          icon: Icons.person_outline_rounded,
                          label: 'Vendor Name',
                          text: vendor.vendor_name,
                        ),
                        Divider(height: 1, indent: 64, color: t.border),
                        buildContactItem(
                          context,
                          icon: Icons.phone_outlined,
                          label: 'Mobile Number',
                          text: vendor.vendor_mobile,
                        ),
                        Divider(height: 1, indent: 64, color: t.border),
                        buildContactItem(
                          context,
                          icon: Icons.email_outlined,
                          label: 'Email',
                          text: vendor.vendor_email,
                        ),
                        Divider(height: 1, indent: 64, color: t.border),
                        buildContactItem(
                          context,
                          icon: Icons.location_on_outlined,
                          label: 'Address',
                          text: vendor.vendor_address,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      // Edit & delete only when there is a vendor.
      bottomNavigationBar: vendor == null
          ? null
          : Padding(
              padding: EdgeInsets.only(bottom: spacingBwtView),
              child: SafeArea(
                minimum: EdgeInsets.fromLTRB(
                  spacingBwtView * 2,
                  0,
                  spacingBwtView * 2,
                  spacingBwtView,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppButton.primary(
                      key: const ValueKey('vendor-edit'),
                      label: 'Edit Vendor',
                      icon: Icons.edit_outlined,
                      onPressed: () {
                        final currentVendor = ref.read(vendorProvider).vendor;
                        if (currentVendor == null || !context.mounted) return;
                        Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) =>
                                AddVendorPage(initialVendor: currentVendor),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButton.secondary(
                      key: const ValueKey('vendor-delete'),
                      label: 'Delete Vendor',
                      icon: Icons.delete_outline_rounded,
                      onPressed: () {
                        final currentVendor = ref.read(vendorProvider).vendor;
                        if (currentVendor != null && context.mounted) {
                          _confirmDelete(context, currentVendor.vendor_mobile);
                        }
                      },
                    ),
                  ],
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

  /// The vendor is optional, so deleting it keeps the user logged in: close
  /// the dialog and stay on Vendor Profile, which now offers "Add vendor".
  void _handlingDelete() {
    if (!mounted) return;
    Navigator.pop(context);
    ToastHelper.success(context, 'Vendor deleted');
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
        _handlingDelete();
      } else if (next.event == VendorEvent.deleteFailure) {
        setState(() => _errorMessage = next.message);
      }
    });

    return Dialog(
      insetPadding: EdgeInsets.all(spacing * 3),
      backgroundColor: context.tokens.surface,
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
                      color: context.tokens.danger,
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
                    foregroundColor: context.tokens.onInk,
                    backgroundColor: context.tokens.ink,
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
                      color: context.tokens.onInk,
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
