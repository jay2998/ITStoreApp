import 'dart:convert';

import 'package:dio/dio.dart';

class ApiErrorHandler {
  ApiErrorHandler._();

  static String extractMessage(
    dynamic error, {
    String defaultMessage = 'An unexpected error occurred.',
  }) {
    if (error is DioException) {
      final responseData = error.response?.data;
      if (responseData != null) {
        if (responseData is Map) {
          if (responseData['message'] != null) {
            return responseData['message'].toString();
          }
          if (responseData['error'] != null) {
            return responseData['error'].toString();
          }
        } else if (responseData is String) {
          try {
            final decoded = jsonDecode(responseData);
            if (decoded is Map && decoded['message'] != null) {
              return decoded['message'].toString();
            }
          } catch (_) {
            if (responseData.isNotEmpty && responseData.length < 200) {
              return responseData;
            }
          }
        }
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return 'Connection timed out. Please check your internet connection.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Unable to reach server. Please check your internet connection.';
      }
      return defaultMessage;
    }
    return defaultMessage;
  }
}
