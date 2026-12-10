import 'package:dio/dio.dart';
import 'package:fog_gen_new/core/api/api_error_handler.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';

import '../../api/api_client.dart';
import '../../api/web_url_constants.dart';
import '../../repo/user_repo.dart';
import '../../responses/del_user_response.dart';
import '../../responses/forgot_pass_response.dart';
import '../../responses/login_response.dart';
import '../../responses/signup_response.dart';
import '../../responses/update_user_response.dart';

class UserRepoImpl implements UserRepo {
  final Dio _dio = ApiClient.dio;

  @override
  Future<LoginResponse> login(
    String mobile,
    String pass,
    String fcmToken,
  ) async {
    final deviceOs = await SharedPreferenceHelper.getDeviceType();
    try {
      final response = await _dio.post(
        WebUrlConstants.loginUser,
        data: FormData.fromMap({
          'mobile': mobile,
          'pass': pass,
          'lng': '',
          'lat': '',
          'tkn': '',
          'l_add': '',
          'os': deviceOs,
          'dev_id': fcmToken,
          'device_id': fcmToken,
        }),
      );

      final data = response.data;
      if (data is! Map) {
        return LoginResponse(
          status: false,
          token: '',
          msg: 'Invalid server response format',
        );
      }

      return LoginResponse.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      logDioError('login', e);
      return LoginResponse(
        status: false,
        token: '',
        msg: extractErrorMessage(e, WebUrlConstants.networkError),
      );
    }
  }

  @override
  Future<SignupResponse> signUp(
    String name,
    String email,
    String mobile,
    String password,
    String dev_info,
    String device_id,
  ) async {
    try {
      final response = await _dio.post(
        WebUrlConstants.signUpUser,
        data: FormData.fromMap({
          'name': name,
          'email': email,
          'mobile': mobile,
          'password': password,
          'dev_info': dev_info,
          'device_id': device_id,
        }),
      );
      final data = response.data;
      if (data is! Map) {
        return SignupResponse(
          status: false,
          msg: 'Invalid server response format',
        );
      }
      return SignupResponse.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      logDioError('signUp', e);
      return SignupResponse(
        status: false,
        msg: extractErrorMessage(e, WebUrlConstants.networkError),
      );
    }
  }

  @override
  Future<ForgotPassResponse> forgotPass(String mobile) async {
    try {
      final response = await _dio.post(
        WebUrlConstants.forgetPass,
        data: FormData.fromMap({'mobile': mobile}),
      );
      final data = response.data;
      if (data is! Map) {
        return ForgotPassResponse(
          status: false,
          msg: 'Invalid server response format',
        );
      }
      return ForgotPassResponse.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      logDioError('forgotPass', e);
      return ForgotPassResponse(
        status: false,
        msg: extractErrorMessage(e, WebUrlConstants.networkError),
      );
    }
  }

  @override
  Future<UpdateUserResponse> updateValue(
    String userId,
    String value,
    String key,
  ) async {
    try {
      final data = FormData.fromMap({'usr_id': userId, key: value});
      final response = await _dio.post(WebUrlConstants.updateUser, data: data);
      final body = response.data;
      if (response.statusCode == 200 && body is Map) {
        return UpdateUserResponse.fromJson(Map<String, dynamic>.from(body));
      }
      throw Exception('Invalid server response');
    } on DioException catch (e) {
      logDioError('updateUser', e);
      throw Exception(extractErrorMessage(e, WebUrlConstants.networkError));
    }
  }

  @override
  Future<DeleteUserResponse> deleteUser(String mobile, String password) async {
    try {
      final data = FormData.fromMap({'mobile': mobile, 'pass': password});
      final response = await _dio.post(WebUrlConstants.delUser, data: data);
      final body = response.data;
      if (response.statusCode == 200 && body is Map) {
        return DeleteUserResponse.fromJson(Map<String, dynamic>.from(body));
      }
      return DeleteUserResponse(msg: 'Invalid server response', status: false);
    } on DioException catch (e) {
      logDioError('deleteUser', e);
      return DeleteUserResponse(
        msg: extractErrorMessage(e, WebUrlConstants.networkError),
        status: false,
      );
    }
  }

  @override
  Future<void> logout({String? userId, String? deviceToken}) async {
    try {
      final map = <String, dynamic>{};
      if (userId != null && userId.isNotEmpty) {
        map['user_id'] = userId;
      }
      if (deviceToken != null && deviceToken.isNotEmpty) {
        map['device_token'] = deviceToken;
      }
      await _dio
          .post(WebUrlConstants.logout, data: FormData.fromMap(map))
          .timeout(const Duration(seconds: 3));
    } on DioException catch (e) {
      logDioError('logout', e);
    } catch (e) {
      AppLogger.w('Logout request failed (proceeding with local cleanup): $e');
    }
  }

  @override
  Future<bool> refreshDeviceToken(
    String deviceToken, {
    String? platform,
    String? oldToken,
  }) async {
    try {
      final map = <String, dynamic>{'device_token': deviceToken};
      if (platform != null && platform.isNotEmpty) {
        map['platform'] = platform;
      }
      if (oldToken != null && oldToken.isNotEmpty) {
        map['old_token'] = oldToken;
      }
      final response = await _dio.post(
        WebUrlConstants.refreshDeviceToken,
        data: FormData.fromMap(map),
      );
      final body = response.data;
      return body is Map && body['status'] == true;
    } on DioException catch (e) {
      logDioError('refreshDeviceToken', e);
      return false;
    } catch (e) {
      AppLogger.w('refreshDeviceToken failed: $e');
      return false;
    }
  }
}
