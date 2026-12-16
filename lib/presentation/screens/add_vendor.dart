import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/data/pojo/vendor_data.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/field_validators.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../utils/auth_helper.dart';

class AddVendorPage extends StatelessWidget {
  const AddVendorPage({super.key, this.initialVendor});

  final VendorData? initialVendor;

  @override
  Widget build(BuildContext context) {
    return AddVendorUI(initialVendor: initialVendor);
  }
}

class AddVendorUI extends ConsumerStatefulWidget {
  const AddVendorUI({super.key, this.initialVendor});

  final VendorData? initialVendor;

  @override
  ConsumerState<AddVendorUI> createState() => _AddVendorPageState();
}

class _AddVendorPageState extends ConsumerState<AddVendorUI> {
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();

  String? _nameError;
  String? _mobileError;
  String? _emailError;
  String? _addressError;
  String? _submitError;

  bool get _isEditing => widget.initialVendor != null;

  bool get _hasChanges {
    final initial = widget.initialVendor;
    if (initial == null) return true;
    return _nameController.text.trim() != initial.vendor_name.trim() ||
        _mobileController.text.trim() != initial.vendor_mobile.trim() ||
        _emailController.text.trim() != initial.vendor_email.trim() ||
        _addressController.text.trim() != initial.vendor_address.trim();
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialVendor;
    if (initial != null) {
      _nameController.text = initial.vendor_name;
      _mobileController.text = initial.vendor_mobile;
      _emailController.text = initial.vendor_email;
      _addressController.text = initial.vendor_address;
    }
    _nameController.addListener(_onFieldChanged);
    _mobileController.addListener(_onFieldChanged);
    _emailController.addListener(_onFieldChanged);
    _addressController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _nameController
      ..removeListener(_onFieldChanged)
      ..dispose();
    _mobileController
      ..removeListener(_onFieldChanged)
      ..dispose();
    _emailController
      ..removeListener(_onFieldChanged)
      ..dispose();
    _addressController
      ..removeListener(_onFieldChanged)
      ..dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (!mounted) return;
    final hasError =
        _nameError != null ||
        _mobileError != null ||
        _emailError != null ||
        _addressError != null ||
        _submitError != null;
    if (!hasError && !_isEditing) return;

    setState(() {
      if (_nameError != null &&
          nameError(
                _nameController.text,
                label: 'Vendor Name',
                maxLength: kVendorNameMaxLength,
              ) ==
              null) {
        _nameError = null;
      }
      if (_mobileError != null && mobileError(_mobileController.text) == null) {
        _mobileError = null;
      }
      if (_emailError != null && emailError(_emailController.text) == null) {
        _emailError = null;
      }
      if (_addressError != null &&
          requiredError(_addressController.text, 'Address') == null) {
        _addressError = null;
      }
      _submitError = null;
    });
  }

  bool _validateFields() {
    final nameErr = nameError(
      _nameController.text,
      label: 'Vendor Name',
      maxLength: kVendorNameMaxLength,
    );
    final mobileErr = mobileError(_mobileController.text);
    final emailErr = emailError(_emailController.text);
    final addressErr = requiredError(_addressController.text, 'Address');

    setState(() {
      _nameError = nameErr;
      _mobileError = mobileErr;
      _emailError = emailErr;
      _addressError = addressErr;
      _submitError = null;
    });

    return nameErr == null &&
        mobileErr == null &&
        emailErr == null &&
        addressErr == null;
  }

  Future<void> _submitVendor() async {
    FocusScope.of(context).unfocus();
    if (_isEditing && !_hasChanges) return;
    if (!_validateFields()) return;

    final vendorName = _nameController.text.trim();
    final vendorMobileNumber = _mobileController.text.trim();
    final vendorEmailAddress = _emailController.text.trim();
    final vendorAddress = _addressController.text.trim();

    final storedUserId = await SharedPreferenceHelper.getUserId();
    final fallbackUserId = widget.initialVendor?.user_id.trim() ?? '';
    final userId =
        storedUserId?.toString() ??
        (fallbackUserId.isNotEmpty ? fallbackUserId : null);
    final currentTime = DateFormat(
      'yyyy-MM-dd HH:mm:ss',
    ).format(DateTime.now());

    AppLogger.d('${_isEditing ? 'Update' : 'Add'} Vendor Params:');
    AppLogger.d('userId: $userId');
    AppLogger.d('vendorName: $vendorName');
    AppLogger.d('vendorMobile: $vendorMobileNumber');
    AppLogger.d('vendorEmail: $vendorEmailAddress');
    AppLogger.d('vendorAddress: $vendorAddress');
    AppLogger.d('createdAt: $currentTime');

    if (!mounted) return;

    if (userId == null) {
      setState(() {
        _submitError = 'User session not found. Please log in again.';
      });
      ToastHelper.show(context, 'User ID not found');
      return;
    }

    final notifier = ref.read(vendorProvider.notifier);
    if (_isEditing) {
      await notifier.updateVendor(
        userId: userId,
        vendorName: vendorName,
        vendorEmail: vendorEmailAddress,
        vendorMobile: vendorMobileNumber,
        vendorAddress: vendorAddress,
      );
    } else {
      await notifier.addVendor(
        userId: userId,
        vendorName: vendorName,
        vendorEmail: vendorEmailAddress,
        vendorMobile: vendorMobileNumber,
        vendorAddress: vendorAddress,
        createdAt: currentTime,
      );
    }
  }

  /// Leaves the vendor step. Opened from Home's banner or Vendor Profile →
  /// pops with [added]; opened right after login/signup (nothing below) → Home.
  void _leave(BuildContext context, {required bool added}) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop(added);
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isSaving = ref.watch(vendorProvider.select((s) => s.isLoading));
    final canPop = Navigator.of(context).canPop();

    ref.listen<VendorViewState>(vendorProvider, (prev, next) {
      if (prev?.eventSeq == next.eventSeq) return;
      if (!context.mounted) return;

      if (next.event == VendorEvent.addSuccess) {
        final message = next.message.trim().isNotEmpty
            ? next.message.trim()
            : 'Vendor added successfully';
        ToastHelper.show(context, message);
        _leave(context, added: true);
      } else if (next.event == VendorEvent.updateSuccess) {
        final message = next.message.trim().isNotEmpty
            ? next.message.trim()
            : 'Vendor details updated successfully';
        ToastHelper.success(context, message);
        _leave(context, added: true);
      } else if (next.event == VendorEvent.addFailure ||
          next.event == VendorEvent.updateFailure) {
        final fallback = _isEditing
            ? 'Error while updating Vendor'
            : 'Error while adding Vendor';
        final error = next.message.trim().isNotEmpty
            ? next.message.trim()
            : fallback;
        setState(() => _submitError = error);
        ToastHelper.error(context, error);
      }
    });

    return PopScope(
      canPop: !isSaving,
      child: Scaffold(
        backgroundColor: t.page,
        appBar: CustomAppBar(
          pageName: _isEditing ? 'Edit Vendor' : 'Add Vendor',
          subtitle: _isEditing
              ? 'Update installer & service partner'
              : 'Installer & service partner',
          isFilter: false,
          showBack: canPop,
          onBack: isSaving ? null : () => _leave(context, added: false),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_isEditing)
                  AppCard(
                    color: t.infoTint,
                    borderColor: t.info.withValues(alpha: 0.25),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.storefront_outlined,
                          size: 17,
                          color: t.info,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Add who installs and services your panels. You can skip now and add this later.',
                            style: AppText.small.copyWith(
                              color: t.ink,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SectionHeader('Vendor Details'),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_submitError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: t.dangerTint,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: t.danger,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  _submitError!,
                                  style: AppText.small.copyWith(
                                    color: t.danger,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      AppTextField(
                        key: const ValueKey('vendor-name'),
                        label: 'Vendor Name',
                        controller: _nameController,
                        keyboardType: TextInputType.name,
                        maxLength: kVendorNameMaxLength,
                        prefixIcon: Icons.person_outline_rounded,
                        errorText: _nameError,
                        enabled: !isSaving,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const ValueKey('vendor-mobile'),
                        label: 'Mobile Number',
                        controller: _mobileController,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        maxLength: 10,
                        showCounter: true,
                        prefixIcon: Icons.phone_outlined,
                        errorText: _mobileError,
                        enabled: !isSaving,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const ValueKey('vendor-email'),
                        label: 'Email',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        maxLength: kEmailMaxLength,
                        prefixIcon: Icons.email_outlined,
                        errorText: _emailError,
                        enabled: !isSaving,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const ValueKey('vendor-address'),
                        label: 'Address',
                        controller: _addressController,
                        keyboardType: TextInputType.streetAddress,
                        maxLines: 2,
                        maxLength: 120,
                        prefixIcon: Icons.location_on_outlined,
                        errorText: _addressError,
                        enabled: !isSaving,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submitVendor(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton.primary(
                  key: const ValueKey('vendor-submit'),
                  label: _isEditing ? 'Update Vendor' : 'Save Vendor',
                  loading: isSaving,
                  onPressed: (_isEditing && !_hasChanges)
                      ? null
                      : _submitVendor,
                ),
                if (!_isEditing) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Center(
                    child: TextButton(
                      key: const ValueKey('vendor-skip'),
                      onPressed: isSaving
                          ? null
                          : () => _leave(context, added: false),
                      child: Text(
                        'Skip for now',
                        style: AppText.bodyStrong.copyWith(
                          color: isSaving ? t.muted : t.inkSoft,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
