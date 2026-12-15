import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../utils/auth_helper.dart';

class AddVendorPage extends StatelessWidget {
  const AddVendorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AddVendorUI();
  }
}

class AddVendorUI extends ConsumerStatefulWidget {
  const AddVendorUI({super.key});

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

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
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
    if (_nameError == null &&
        _mobileError == null &&
        _emailError == null &&
        _addressError == null &&
        _submitError == null) {
      return;
    }
    setState(() {
      if (_nameError != null && _nameController.text.trim().isNotEmpty) {
        _nameError = null;
      }
      if (_mobileError != null && _mobileController.text.trim().length == 10) {
        _mobileError = null;
      }
      if (_emailError != null &&
          _emailRegex.hasMatch(_emailController.text.trim())) {
        _emailError = null;
      }
      if (_addressError != null && _addressController.text.trim().isNotEmpty) {
        _addressError = null;
      }
      _submitError = null;
    });
  }

  bool _validateFields() {
    final name = _nameController.text.trim();
    final mobile = _mobileController.text.trim();
    final email = _emailController.text.trim();
    final address = _addressController.text.trim();

    final nameErr = name.isEmpty ? 'Enter vendor name' : null;
    final mobileErr = mobile.isEmpty
        ? 'Enter vendor mobile number'
        : (mobile.length != 10
              ? 'Mobile number must be exactly 10 digits'
              : null);
    final emailErr = email.isEmpty
        ? 'Enter vendor email address'
        : (!_emailRegex.hasMatch(email) ? 'Enter a valid email address' : null);
    final addressErr = address.isEmpty ? 'Enter vendor address' : null;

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
    if (!_validateFields()) return;

    final vendorName = _nameController.text.trim();
    final vendorMobileNumber = _mobileController.text.trim();
    final vendorEmailAddress = _emailController.text.trim();
    final vendorAddress = _addressController.text.trim();

    final userId = await SharedPreferenceHelper.getUserId();
    final currentTime = DateFormat(
      'yyyy-MM-dd HH:mm:ss',
    ).format(DateTime.now());

    AppLogger.d('Add Vendor Params:');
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

    await ref
        .read(vendorProvider.notifier)
        .addVendor(
          userId: userId.toString(),
          vendorName: vendorName,
          vendorEmail: vendorEmailAddress,
          vendorMobile: vendorMobileNumber,
          vendorAddress: vendorAddress,
          createdAt: currentTime,
        );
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
      } else if (next.event == VendorEvent.addFailure) {
        final error = next.message.trim().isNotEmpty
            ? next.message.trim()
            : 'Error while adding Vendor';
        setState(() => _submitError = error);
        ToastHelper.error(context, error);
      }
    });

    return PopScope(
      canPop: !isSaving,
      child: Scaffold(
        backgroundColor: t.page,
        appBar: CustomAppBar(
          pageName: 'Add Vendor',
          subtitle: 'Installer & service partner',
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
                AppCard(
                  color: t.infoTint,
                  borderColor: t.info.withValues(alpha: 0.25),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.storefront_outlined, size: 17, color: t.info),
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
                        maxLength: 60,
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
                        maxLength: 80,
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
                  label: 'Save Vendor',
                  loading: isSaving,
                  onPressed: _submitVendor,
                ),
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
            ),
          ),
        ),
      ),
    );
  }
}
