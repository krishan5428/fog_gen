import '../responses/del_user_response.dart';
import '../responses/forgot_pass_response.dart';
import '../responses/login_response.dart';
import '../responses/signup_response.dart';
import '../responses/update_user_response.dart';

abstract class UserRepo {
  Future<LoginResponse> login(String mobile, String password, String fcmToken);

  Future<ForgotPassResponse> sendSignupEmailCode({
    required String email,
    String mobile = '',
  });

  Future<SignupResponse> signUp(
    String name,
    String email,
    String mobile,
    String pass,
    String dev_info,
    String device_id, {
    String otp = '',
  });

  Future<ForgotPassResponse> forgotPass(String mobile);

  Future<ForgotPassResponse> resetPassword({
    required String identifier,
    required String otp,
    required String newPassword,
  });

  Future<UpdateUserResponse> updateValue(
    String userId,
    String value,
    String key, {
    String? currentPassword,
  });

  Future<DeleteUserResponse> deleteUser(String mobile, String password);

  Future<void> logout({String? userId, String? deviceToken});

  Future<bool> refreshDeviceToken(
    String deviceToken, {
    String? platform,
    String? oldToken,
  });
}
