import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/repo/user_repo.dart';
import 'forgot_pass_state.dart';

class ForgetPswdCubit extends Cubit<ForgetPswdState> {
  final UserRepo repository;

  ForgetPswdCubit({required this.repository}) : super(ForgetPswdStateInitial());

  Future<void> forgetPassword({required String mobile}) async {
    final identifier = mobile.trim();
    if (identifier.isEmpty) {
      emit(const ForgetPswdStateError(error: 'Mobile cannot be empty'));
      return;
    }

    emit(ForgetPswdStateLoading());

    try {
      final response = await repository.forgotPass(identifier);

      if (response.status) {
        emit(
          ForgetPswdStateSuccess(
            msg: response.msg,
            maskedEmail: response.maskedEmail,
          ),
        );
      } else {
        emit(ForgetPswdStateError(error: response.msg));
      }
    } catch (e) {
      emit(
        const ForgetPswdStateError(
          error: 'Something went wrong. Please try again.',
        ),
      );
    }
  }

  Future<void> resetPassword({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    if (identifier.trim().isEmpty ||
        otp.trim().isEmpty ||
        newPassword.trim().isEmpty) {
      emit(
        const ForgetPswdStateError(
          error: 'Code and new password are required.',
        ),
      );
      return;
    }

    emit(ForgetPswdStateLoading());

    try {
      final response = await repository.resetPassword(
        identifier: identifier.trim(),
        otp: otp.trim(),
        newPassword: newPassword.trim(),
      );

      if (response.status) {
        emit(ForgetPswdStateResetSuccess(msg: response.msg));
      } else {
        emit(
          ForgetPswdStateError(
            error: response.msg.isNotEmpty
                ? response.msg
                : 'Failed to reset password.',
          ),
        );
      }
    } catch (e) {
      emit(
        const ForgetPswdStateError(
          error: 'Something went wrong. Please try again.',
        ),
      );
    }
  }
}
