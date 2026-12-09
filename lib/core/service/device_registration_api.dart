import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:super_flutter/core/error/exceptions/validation_exception.dart';
import 'package:super_flutter/core/network/api_endpoints.dart';
import 'package:super_flutter/core/network/dio_client.dart';
import 'package:super_flutter/core/network/network_exception_mapper.dart';

/// Registers and removes this device's push token on the server.
@lazySingleton
class DeviceRegistrationApi {
  DeviceRegistrationApi(this._dioClient);

  final DioClient _dioClient;

  /// POST /api/v1/devices
  Future<bool> createDevice({
    required String token,
    required String platform,
    String? deviceName,
  }) => _send(
    () => _dioClient.dio.post<dynamic>(
      ApiEndpoints.device,
      data: <String, dynamic>{
        'token': token,
        'platform': platform,
        'device_name': ?deviceName,
      },
    ),
  );

  /// DELETE /api/v1/devices
  Future<bool> deleteDevice({required String token}) => _send(
    () => _dioClient.dio.delete<dynamic>(
      ApiEndpoints.device,
      data: <String, dynamic>{'token': token},
    ),
  );

  Future<bool> _send(Future<Response<dynamic>> Function() request) async {
    try {
      final response = await request();
      final body = response.data;
      if (body is Map && body['success'] == false) {
        final message =
            (body['message'] as String?) ?? 'The device request failed.';
        final fieldErrors = NetworkException.fieldErrorsFrom(body);
        if (fieldErrors.isNotEmpty) {
          throw ValidationException(message, fieldErrors: fieldErrors);
        }
        throw BadRequestException(message, statusCode: response.statusCode);
      }
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      throw NetworkException.fromDioException(e);
    }
  }
}
