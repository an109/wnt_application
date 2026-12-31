import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wander_nova/core/error/api_error.dart';

DioException bad(int status, dynamic data) {
  final ro = RequestOptions(path: '/x');
  return DioException.badResponse(
    statusCode: status,
    requestOptions: ro,
    response: Response(requestOptions: ro, statusCode: status, data: data),
  );
}

void main() {
  test('uses the server error over Dio boilerplate', () {
    expect(ApiError.message(bad(400, {'success': false, 'error': 'No flights found for this route'})),
        'No flights found for this route');
  });

  test('DRF detail and field errors', () {
    expect(ApiError.message(bad(403, {'detail': 'Not allowed.'})), 'Not allowed.');
    expect(ApiError.message(bad(400, {'email': ['Enter a valid email.']})), 'Email: Enter a valid email.');
  });

  test('401 token messages become a session message', () {
    expect(ApiError.message(bad(401, {'detail': 'Given token not valid for any token type', 'code': 'token_not_valid'})),
        'Your session has expired. Please log in again.');
    expect(ApiError.message(bad(401, null)), 'Your session has expired. Please log in again.');
  });

  test('never returns Dio developer text', () {
    final m = ApiError.message(bad(500, '<html>oops</html>'));
    expect(m.contains('validateStatus'), isFalse);
    expect(m, 'Our server is having trouble right now. Please try again shortly.');
  });

  test('connection errors', () {
    final e = DioException.connectionError(requestOptions: RequestOptions(path: '/x'), reason: 'x');
    expect(ApiError.message(e), startsWith('No internet connection'));
  });

  group('sanitize', () {
    test('supplier names never reach the user', () {
      expect(ApiError.sanitize('Akbar API is not working'), ApiError.supplierUnavailable);
      expect(ApiError.message(bad(502, {'error': 'Akbar SmartPricer failed: timeout'})), ApiError.supplierUnavailable);
      expect(ApiError.sanitize('Supplier error 5001'), ApiError.supplierUnavailable);
    });

    test('raw exceptions become plain sentences', () {
      expect(ApiError.sanitize("type 'Null' is not a subtype of type 'String'"), 'Something went wrong. Please try again.');
      expect(ApiError.sanitize('Error: DioException [bad response]: This exception was thrown because the response has a status code of 401'),
          'Something went wrong. Please try again.');
      expect(ApiError.sanitize('SocketException: Failed host lookup'), startsWith('No internet connection'));
      expect(ApiError.sanitize('1601 No Record found'), startsWith('This search has expired'));
    });

    test('ordinary messages pass through', () {
      expect(ApiError.sanitize('Please fill in all required fields'), 'Please fill in all required fields');
      expect(ApiError.sanitize('Passwords do not match'), 'Passwords do not match');
    });
  });
}
