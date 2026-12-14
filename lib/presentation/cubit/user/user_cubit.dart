import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/data/pojo/user_data.dart';
import '../../../core/repo/user_repo.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';

part 'user_state.dart';

class UserCubit extends Cubit<UserState> {
  final UserRepo userRepo;

  UserCubit(this.userRepo) : super(UserInitial());

  void login(String mobile, String pass, String? deviceToken) async {
    emit(UserLoading());
    try {
      final response = await userRepo.login(mobile, pass, deviceToken ?? "");
      if (kDebugMode) {
        AppLogger.d(
          "Login response: status=${response.status}, msg=${response.msg}",
        );
      }

      if (response.status && response.data != null) {
        emit(
          UserLoginSuccess(
            user: response.data!,
            token: response.token,
            vendorAdded: response.vendorAdded,
          ),
        );
      } else {
        emit(
          UserLoginFailure(
            message: response.msg.isNotEmpty ? response.msg : "Login failed",
          ),
        );
      }
    } catch (e) {
      emit(UserLoginFailure(message: e.toString()));
    }
  }

  Future<void> sendSignupEmailCode({
    required String email,
    String mobile = '',
  }) async {
    emit(UserLoading());
    try {
      final response = await userRepo.sendSignupEmailCode(
        email: email,
        mobile: mobile,
      );
      if (response.status) {
        emit(
          UserSignupOtpSent(
            message: response.msg.isNotEmpty
                ? response.msg
                : 'Verification code sent to your email.',
          ),
        );
      } else {
        emit(
          UserSignupOtpFailure(
            message: response.msg.isNotEmpty
                ? response.msg
                : 'Could not send verification code.',
          ),
        );
      }
    } catch (e) {
      emit(UserSignupOtpFailure(message: e.toString()));
    }
  }

  void signUp({
    required String name,
    required String email,
    required String mobile,
    required String password,
    required String devInfo,
    required String deviceId,
    String otp = '',
  }) async {
    emit(UserLoading());
    try {
      final response = await userRepo.signUp(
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
        emit(
          UserSignUpSuccess(
            message: response.msg,
            user: response.data,
            token: response.token,
            vendorAdded: response.vendorAdded,
          ),
        );
      } else {
        emit(
          UserSignUpFailure(
            message: response.msg.isNotEmpty ? response.msg : "Signup failed",
          ),
        );
      }
    } catch (e) {
      emit(UserSignUpFailure(message: e.toString()));
    }
  }

  void forgotPass({required String mobile}) async {
    emit(UserLoading());
    try {
      final response = await userRepo.forgotPass(mobile);

      if (response.status) {
        emit(UserForgotPassSuccess(message: response.msg));
      } else {
        emit(UserForgotPassFailure(message: response.msg));
      }
    } catch (e) {
      emit(UserForgotPassFailure(message: e.toString()));
    }
  }

  void updateUser({
    required String userId,
    required String value,
    required String key,
    String? currentPassword,
  }) async {
    AppLogger.d('waiting for updateUser response');
    emit(UserLoading());
    try {
      final response = await userRepo.updateValue(
        userId,
        value,
        key,
        currentPassword: currentPassword,
      );

      emit(UserUpdateSuccess(message: response.msg));
    } catch (e) {
      emit(UserUpdateFailure(message: e.toString()));
    }
  }

  void deleteUser({required String mobile, required String password}) async {
    emit(UserLoading());
    try {
      final response = await userRepo.deleteUser(mobile, password);
      if (response.status) {
        emit(UserDeleteSuccess(message: response.msg));
      } else {
        emit(
          UserDeleteFailure(
            message: response.msg.isNotEmpty ? response.msg : 'Delete failed',
          ),
        );
      }
    } catch (e) {
      emit(UserDeleteFailure(message: e.toString()));
    }
  }
}
