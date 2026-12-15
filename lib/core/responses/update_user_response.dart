class UpdateUserResponse {
  final bool status;
  final String msg;

  UpdateUserResponse({this.status = true, required this.msg});

  factory UpdateUserResponse.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status'];
    final parsedStatus =
        rawStatus == true ||
        rawStatus == 1 ||
        rawStatus == '1' ||
        rawStatus == 'true';
    return UpdateUserResponse(
      status: parsedStatus,
      msg: (json['message'] ?? json['msg'] ?? 'Unknown error').toString(),
    );
  }
}
