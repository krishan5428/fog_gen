import '../data/pojo/user_data.dart';

class SignupResponse {
  final bool status;
  final String msg;
  final UserData? data;
  final String token;
  final bool vendorAdded;

  SignupResponse({
    required this.status,
    required this.msg,
    this.data,
    this.token = '',
    this.vendorAdded = false,
  });

  factory SignupResponse.fromJson(Map<String, dynamic> json) {
    return SignupResponse(
      status: json['status'] ?? false,
      msg: json['msg'] ?? '',
      data: json['data'] is Map
          ? UserData.fromJson(Map<String, dynamic>.from(json['data']))
          : null,
      token: json['token']?.toString() ?? '',
      vendorAdded: json['vendor_added'] == true,
    );
  }
}
