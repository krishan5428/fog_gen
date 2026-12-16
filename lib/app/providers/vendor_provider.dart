import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/pojo/vendor_data.dart';
import '../../core/repo/vendor_repo.dart';
import '../../utils/auth_helper.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

enum VendorEvent {
  none,
  loaded,
  loadFailure,
  addSuccess,
  addFailure,
  updateSuccess,
  updateFailure,
  deleteSuccess,
  deleteFailure,
}

@immutable
class VendorViewState {
  const VendorViewState({
    this.hasLoaded = false,
    this.isLoading = false,
    this.vendor,
    this.event = VendorEvent.none,
    this.message = '',
    this.eventSeq = 0,
  });

  final bool hasLoaded;
  final bool isLoading;
  final VendorData? vendor;
  final VendorEvent event;
  final String message;
  final int eventSeq;

  VendorViewState copyWith({
    bool? hasLoaded,
    bool? isLoading,
    VendorData? vendor,
    bool clearVendor = false,
    VendorEvent? event,
    String? message,
    int? eventSeq,
  }) {
    return VendorViewState(
      hasLoaded: hasLoaded ?? this.hasLoaded,
      isLoading: isLoading ?? this.isLoading,
      vendor: clearVendor ? null : (vendor ?? this.vendor),
      event: event ?? this.event,
      message: message ?? this.message,
      eventSeq: eventSeq ?? this.eventSeq,
    );
  }
}

class VendorNotifier extends Notifier<VendorViewState> {
  bool _disposed = false;

  VendorRepo get _repo => ref.read(vendorRepoProvider);

  @override
  VendorViewState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (prev?.isLoggedIn == true && !next.isLoggedIn) {
        _setState(const VendorViewState(hasLoaded: true));
      }
    });
    return const VendorViewState();
  }

  void _setState(VendorViewState next) {
    if (_disposed) return;
    state = next;
  }

  Future<VendorData?> loadCached() async {
    final cached = await SharedPreferenceHelper.getVendorData();
    _setState(
      state.copyWith(
        hasLoaded: true,
        isLoading: false,
        vendor: cached,
        clearVendor: cached == null,
        event: VendorEvent.loaded,
        eventSeq: state.eventSeq + 1,
      ),
    );
    return cached;
  }

  Future<VendorData?> fetchVendor({required String userId}) async {
    _setState(state.copyWith(isLoading: true, event: VendorEvent.none));
    try {
      final response = await _repo.getVendor(userId);
      if (response.status && response.vendorData.isNotEmpty) {
        final vendor = response.vendorData.last;
        await SharedPreferenceHelper.saveVendorData(vendor);
        _setState(
          state.copyWith(
            hasLoaded: true,
            isLoading: false,
            vendor: vendor,
            event: VendorEvent.loaded,
            eventSeq: state.eventSeq + 1,
          ),
        );
        return vendor;
      }

      _setState(
        state.copyWith(
          hasLoaded: true,
          isLoading: false,
          clearVendor: true,
          event: VendorEvent.loadFailure,
          message: 'No Data Found',
          eventSeq: state.eventSeq + 1,
        ),
      );
      return null;
    } catch (e) {
      _setState(
        state.copyWith(
          hasLoaded: true,
          isLoading: false,
          event: VendorEvent.loadFailure,
          message: e.toString(),
          eventSeq: state.eventSeq + 1,
        ),
      );
      return null;
    }
  }

  Future<VendorViewState> addVendor({
    required String userId,
    required String vendorName,
    required String vendorEmail,
    required String vendorMobile,
    required String vendorAddress,
    required String createdAt,
  }) async {
    _setState(
      state.copyWith(isLoading: true, event: VendorEvent.none, message: ''),
    );
    try {
      final response = await _repo.addVendor(
        userId,
        vendorName,
        vendorEmail,
        vendorMobile,
        vendorAddress,
        createdAt,
      );

      if (response.status) {
        final vendor = VendorData(
          user_id: userId,
          vendor_name: vendorName,
          vendor_email: vendorEmail,
          vendor_mobile: vendorMobile,
          vendor_address: vendorAddress,
        );
        await SharedPreferenceHelper.saveVendorData(vendor);
        final next = state.copyWith(
          hasLoaded: true,
          isLoading: false,
          vendor: vendor,
          event: VendorEvent.addSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        event: VendorEvent.addFailure,
        message: response.msg,
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        event: VendorEvent.addFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<VendorViewState> updateVendor({
    required String userId,
    required String vendorName,
    required String vendorEmail,
    required String vendorMobile,
    required String vendorAddress,
  }) async {
    _setState(
      state.copyWith(isLoading: true, event: VendorEvent.none, message: ''),
    );
    try {
      final response = await _repo.updateVendor(
        userId,
        vendorName,
        vendorEmail,
        vendorMobile,
        vendorAddress,
      );

      if (response.status) {
        final vendor = VendorData(
          user_id: userId,
          vendor_name: vendorName,
          vendor_email: vendorEmail,
          vendor_mobile: vendorMobile,
          vendor_address: vendorAddress,
        );
        await SharedPreferenceHelper.saveVendorData(vendor);
        final next = state.copyWith(
          hasLoaded: true,
          isLoading: false,
          vendor: vendor,
          event: VendorEvent.updateSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        event: VendorEvent.updateFailure,
        message: response.msg,
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        event: VendorEvent.updateFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<VendorViewState> deleteVendor({required String mobile}) async {
    _setState(
      state.copyWith(isLoading: true, event: VendorEvent.none, message: ''),
    );
    try {
      final response = await _repo.deleteVendor(mobile);
      if (response.status) {
        await SharedPreferenceHelper.clearVendorData();
        final next = state.copyWith(
          hasLoaded: true,
          isLoading: false,
          clearVendor: true,
          event: VendorEvent.deleteSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        event: VendorEvent.deleteFailure,
        message: response.msg,
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        event: VendorEvent.deleteFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<void> clear({bool clearStorage = true}) async {
    if (clearStorage) {
      await SharedPreferenceHelper.clearVendorData();
    }
    _setState(const VendorViewState(hasLoaded: true));
  }
}

final vendorProvider = NotifierProvider<VendorNotifier, VendorViewState>(
  VendorNotifier.new,
);
