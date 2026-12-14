class ForgotPassResponse {
  final bool status;
  final String msg;
  final String maskedEmail;

  ForgotPassResponse({
    required this.status,
    required this.msg,
    this.maskedEmail = '',
  });

  factory ForgotPassResponse.fromJson(Map<String, dynamic> json) {
    return ForgotPassResponse(
      status: json['status'] == true,
      msg: json['msg']?.toString() ?? '',
      maskedEmail: json['masked_email']?.toString() ?? '',
    );
  }
}
