import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/pojo/user_data.dart';
import '../../core/logging/app_logger.dart';
import '../../core/repo/user_repo.dart';
import '../../utils/auth_helper.dart';
import 'core_providers.dart';

enum AuthFlow { login, signup, forgotPassword, profile, deleteAccount }

enum AuthEvent {
  none,
  loginSuccess,
  loginFailure,
  signupOtpSent,
  signupOtpFailure,
  signupSuccess,
  signupFailure,
  forgotOtpSent,
  forgotOtpFailure,
  passwordResetSuccess,
  passwordResetFailure,
  updateSuccess,
  updateFailure,
  deleteSuccess,
  deleteFailure,
  loggedOut,
}

@immutable
class AuthState {
  const AuthState({
    this.hydrated = false,
    this.isLoggedIn = false,
    this.user,
    this.token = '',
    this.vendorAdded = false,
    this.isLoading = false,
    this.flow,
    this.event = AuthEvent.none,
    this.message = '',
    this.maskedEmail = '',
    this.eventSeq = 0,
  });

  final bool hydrated;
  final bool isLoggedIn;
  final UserData? user;
  final String token;
  final bool vendorAdded;
  final bool isLoading;
  final AuthFlow? flow;
  final AuthEvent event;
  final String message;
  final String maskedEmail;
  final int eventSeq;

  AuthState copyWith({
    bool? hydrated,
    bool? isLoggedIn,
    UserData? user,
    bool clearUser = false,
    String? token,
    bool? vendorAdded,
    bool? isLoading,
    AuthFlow? flow,
    bool clearFlow = false,
    AuthEvent? event,
    String? message,
    String? maskedEmail,
    int? eventSeq,
  }) {
    return AuthState(
      hydrated: hydrated ?? this.hydrated,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      user: clearUser ? null : (user ?? this.user),
      token: token ?? this.token,
      vendorAdded: vendorAdded ?? this.vendorAdded,
      isLoading: isLoading ?? this.isLoading,
      flow: clearFlow ? null : (flow ?? this.flow),
      event: event ?? this.event,
      message: message ?? this.message,
      maskedEmail: maskedEmail ?? this.maskedEmail,
      eventSeq: eventSeq ?? this.eventSeq,
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  bool _disposed = false;

  UserRepo get _repo => ref.read(userRepoProvider);

  @override
  AuthState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return const AuthState();
  }

  void _setState(AuthState next) {
    if (_disposed) return;
    state = next;
  }

  Future<UserData?> loadCachedUser() async {
    final loggedIn = await SharedPreferenceHelper.getLoginState();
    final user = await SharedPreferenceHelper.getUserData();
    final token = (await SharedPreferenceHelper.getToken()) ?? '';
    _setState(
      state.copyWith(
        hydrated: true,
        isLoggedIn: loggedIn,
        user: user,
        clearUser: user == null,
        token: token,
      ),
    );
    return user;
  }

  Future<AuthState> login({
    required String mobile,
    required String password,
    String deviceToken = '',
    String deviceType = '',
  }) async {
    _setState(
      state.copyWith(
        isLoading: true,
        flow: AuthFlow.login,
        event: AuthEvent.none,
        message: '',
      ),
    );

    try {
      final response = await _repo.login(mobile, password, deviceToken);
      if (kDebugMode) {
        AppLogger.d(
          'Login response: status=${response.status}, msg=${response.msg}',
        );
      }

      if (response.status && response.data != null) {
        final user = response.data!;
        await SharedPreferenceHelper.setLoginState(
          true,
          user.usrId,
          deviceType,
        );
        if (response.token.isNotEmpty) {
          await SharedPreferenceHelper.saveToken(response.token);
        } else {
          await SharedPreferenceHelper.clearToken();
        }
        await SharedPreferenceHelper.saveUserData(user);

        final next = state.copyWith(
          hydrated: true,
          isLoggedIn: true,
          user: user,
          token: response.token,
          vendorAdded: response.vendorAdded,
          isLoading: false,
          flow: AuthFlow.login,
          event: AuthEvent.loginSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.login,
        event: AuthEvent.loginFailure,
        message: response.msg.isNotEmpty ? response.msg : 'Login failed',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.login,
        event: AuthEvent.loginFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<AuthState> sendSignupEmailCode({
    required String email,
    String mobile = '',
  }) async {
    _setState(
      state.copyWith(
        isLoading: true,
        flow: AuthFlow.signup,
        event: AuthEvent.none,
        message: '',
      ),
    );

    try {
      final response = await _repo.sendSignupEmailCode(
        email: email,
        mobile: mobile,
      );
      if (response.status) {
        final next = state.copyWith(
          isLoading: false,
          flow: AuthFlow.signup,
          event: AuthEvent.signupOtpSent,
          message: response.msg.isNotEmpty
              ? response.msg
              : 'Verification code sent to your email.',
          maskedEmail: response.maskedEmail,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.signup,
        event: AuthEvent.signupOtpFailure,
        message: response.msg.isNotEmpty
            ? response.msg
            : 'Could not send verification code.',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.signup,
        event: AuthEvent.signupOtpFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<AuthState> signUp({
    required String name,
    required String email,
    required String mobile,
    required String password,
    required String devInfo,
    required String deviceId,
    String otp = '',
  }) async {
    _setState(
      state.copyWith(
        isLoading: true,
        flow: AuthFlow.signup,
        event: AuthEvent.none,
        message: '',
      ),
    );

    try {
      final response = await _repo.signUp(
        name,
        email,
        mobile,
        password,
        devInfo,
        deviceId,
        otp: otp,
      );
      if (kDebugMode) {
        AppLogger.d(
          'Signup response : status=${response.status}, msg =${response.msg}',
        );
      }

      if (response.status) {
        final user = response.data;
        final loggedIn = user != null && response.token.isNotEmpty;
        if (loggedIn) {
          await SharedPreferenceHelper.setLoginState(true, user.usrId, devInfo);
          await SharedPreferenceHelper.saveToken(response.token);
          await SharedPreferenceHelper.saveUserData(user);
        }

        final next = state.copyWith(
          hydrated: loggedIn ? true : state.hydrated,
          isLoggedIn: loggedIn ? true : state.isLoggedIn,
          user: user ?? state.user,
          token: response.token.isNotEmpty ? response.token : state.token,
          vendorAdded: response.vendorAdded,
          isLoading: false,
          flow: AuthFlow.signup,
          event: AuthEvent.signupSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.signup,
        event: AuthEvent.signupFailure,
        message: response.msg.isNotEmpty ? response.msg : 'Signup failed',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.signup,
        event: AuthEvent.signupFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<AuthState> forgotPassword({required String mobile}) async {
    final identifier = mobile.trim();
    if (identifier.isEmpty) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.forgotOtpFailure,
        message: 'Mobile cannot be empty',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }

    _setState(
      state.copyWith(
        isLoading: true,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.none,
        message: '',
      ),
    );

    try {
      final response = await _repo.forgotPass(identifier);
      if (response.status) {
        final next = state.copyWith(
          isLoading: false,
          flow: AuthFlow.forgotPassword,
          event: AuthEvent.forgotOtpSent,
          message: response.msg,
          maskedEmail: response.maskedEmail,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.forgotOtpFailure,
        message: response.msg,
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (_) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.forgotOtpFailure,
        message: 'Something went wrong. Please try again.',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<AuthState> resetPassword({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    if (identifier.trim().isEmpty ||
        otp.trim().isEmpty ||
        newPassword.trim().isEmpty) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.passwordResetFailure,
        message: 'Code and new password are required.',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }

    _setState(
      state.copyWith(
        isLoading: true,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.none,
        message: '',
      ),
    );

    try {
      final response = await _repo.resetPassword(
        identifier: identifier.trim(),
        otp: otp.trim(),
        newPassword: newPassword.trim(),
      );
      if (response.status) {
        final next = state.copyWith(
          isLoading: false,
          flow: AuthFlow.forgotPassword,
          event: AuthEvent.passwordResetSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.passwordResetFailure,
        message: response.msg.isNotEmpty
            ? response.msg
            : 'Failed to reset password.',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (_) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.forgotPassword,
        event: AuthEvent.passwordResetFailure,
        message: 'Something went wrong. Please try again.',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<AuthState> updateUser({
    required String userId,
    required String value,
    required String key,
    String? currentPassword,
  }) async {
    AppLogger.d('waiting for updateUser response');
    _setState(
      state.copyWith(
        isLoading: true,
        flow: AuthFlow.profile,
        event: AuthEvent.none,
        message: '',
      ),
    );

    try {
      final response = await _repo.updateValue(
        userId,
        value,
        key,
        currentPassword: currentPassword,
      );
      if (response.status) {
        final next = state.copyWith(
          isLoading: false,
          flow: AuthFlow.profile,
          event: AuthEvent.updateSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.profile,
        event: AuthEvent.updateFailure,
        message: response.msg.isNotEmpty ? response.msg : 'Update failed',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.profile,
        event: AuthEvent.updateFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<AuthState> deleteUser({
    required String mobile,
    required String password,
  }) async {
    _setState(
      state.copyWith(
        isLoading: true,
        flow: AuthFlow.deleteAccount,
        event: AuthEvent.none,
        message: '',
      ),
    );

    try {
      final response = await _repo.deleteUser(mobile, password);
      if (response.status) {
        final next = state.copyWith(
          isLoading: false,
          flow: AuthFlow.deleteAccount,
          event: AuthEvent.deleteSuccess,
          message: response.msg,
          eventSeq: state.eventSeq + 1,
        );
        _setState(next);
        return next;
      }

      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.deleteAccount,
        event: AuthEvent.deleteFailure,
        message: response.msg.isNotEmpty ? response.msg : 'Delete failed',
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    } catch (e) {
      final next = state.copyWith(
        isLoading: false,
        flow: AuthFlow.deleteAccount,
        event: AuthEvent.deleteFailure,
        message: e.toString(),
        eventSeq: state.eventSeq + 1,
      );
      _setState(next);
      return next;
    }
  }

  Future<void> logout({bool callServer = true}) async {
    if (callServer) {
      try {
        final userId = await SharedPreferenceHelper.getUserId();
        final deviceToken = await SharedPreferenceHelper.getDeviceToken();
        await _repo.logout(
          userId: userId?.toString(),
          deviceToken: deviceToken,
        );
      } catch (e) {
        AppLogger.w('Server logout skipped/failed: $e');
      }
    }
    await SharedPreferenceHelper.clearLoginState();
    _setState(
      state.copyWith(
        hydrated: true,
        isLoggedIn: false,
        clearUser: true,
        token: '',
        vendorAdded: false,
        isLoading: false,
        clearFlow: true,
        event: AuthEvent.loggedOut,
        message: '',
        maskedEmail: '',
        eventSeq: state.eventSeq + 1,
      ),
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
