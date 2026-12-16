import 'package:dio/dio.dart';
import 'package:fog_gen_new/core/api/api_error_handler.dart';

import '../../../utils/auth_helper.dart';
import '../../api/api_client.dart';
import '../../api/web_url_constants.dart';
import '../../repo/vendor_repo.dart';
import '../../responses/add_vendor_response.dart';
import '../../responses/del_vendor_response.dart';
import '../../responses/get_vendor_response.dart';

class VendorRepoImpl implements VendorRepo {
  final Dio _dio = ApiClient.dio;

  @override
  Future<AddVendorResponse> addVendor(
    String userId,
    String vendorName,
    String vendorEmail,
    String vendorMobile,
    String vendorAddress,
    String createdAt,
  ) => _saveVendor(
    action: 'addVendor',
    userId: userId,
    vendorName: vendorName,
    vendorEmail: vendorEmail,
    vendorMobile: vendorMobile,
    vendorAddress: vendorAddress,
  );

  @override
  Future<AddVendorResponse> updateVendor(
    String userId,
    String vendorName,
    String vendorEmail,
    String vendorMobile,
    String vendorAddress,
  ) => _saveVendor(
    action: 'updateVendor',
    userId: userId,
    vendorName: vendorName,
    vendorEmail: vendorEmail,
    vendorMobile: vendorMobile,
    vendorAddress: vendorAddress,
  );

  Future<AddVendorResponse> _saveVendor({
    required String action,
    required String userId,
    required String vendorName,
    required String vendorEmail,
    required String vendorMobile,
    required String vendorAddress,
  }) async {
    try {
      final response = await _dio.post(
        WebUrlConstants.addVendor,
        data: FormData.fromMap({
          'usr_id': userId,
          'vendor_name': vendorName,
          'vendor_email': vendorEmail,
          'vendor_mob_no': vendorMobile,
          'vendor_address': vendorAddress,
        }),
      );
      final data = response.data;
      if (data is! Map) {
        return AddVendorResponse(
          status: false,
          msg: 'Invalid server response format',
          vendorId: 0,
        );
      }
      return AddVendorResponse.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      logDioError(action, e);
      return AddVendorResponse(
        status: false,
        msg: extractErrorMessage(e, WebUrlConstants.networkError),
        vendorId: 0,
      );
    } catch (_) {
      return AddVendorResponse(
        status: false,
        msg: 'Unexpected error while saving vendor.',
        vendorId: 0,
      );
    }
  }

  @override
  Future<GetVendorResponse> getVendor(String userId) async {
    try {
      final response = await _dio.post(
        WebUrlConstants.getVendor,
        data: FormData.fromMap({'usr_id': userId}),
      );
      final data = response.data;
      if (data is! Map) {
        throw Exception('Invalid server response format');
      }
      return GetVendorResponse.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      logDioError('getVendor', e);
      throw Exception(
        extractErrorMessage(
          e,
          'Failed to fetch vendor list. Please try again.',
        ),
      );
    } catch (_) {
      throw Exception('Unexpected error while fetching vendors.');
    }
  }

  @override
  Future<DeleteVendorResponse> deleteVendor(String vendorMobile) async {
    try {
      // del_vendor.php clears the vendor stored in the logged-in user's row.
      final userId = await SharedPreferenceHelper.getUserId();
      final response = await _dio.post(
        WebUrlConstants.delVendor,
        data: FormData.fromMap({'usr_id': userId?.toString() ?? ''}),
      );
      final data = response.data;
      if (data is! Map) {
        return DeleteVendorResponse(
          status: false,
          msg: 'Invalid server response format',
        );
      }
      return DeleteVendorResponse.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      logDioError('deleteVendor', e);
      return DeleteVendorResponse(
        status: false,
        msg: extractErrorMessage(
          e,
          'Failed to delete vendor. Please try again.',
        ),
      );
    } catch (_) {
      return DeleteVendorResponse(
        status: false,
        msg: 'Unexpected error while deleting vendor.',
      );
    }
  }
}
