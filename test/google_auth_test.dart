import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/runa/google_auth.dart';

void main() {
  test('lee el código de error de Google', () {
    expect(googleErrorCode(PlatformException(code: 'sign_in_failed', message: 'com.google.android.gms.common.api.ApiException: 10: ')), '10');
    expect(googleErrorCode(PlatformException(code: 'sign_in_failed', message: 'com.google.android.gms.common.api.ApiException: 12500: ')), '12500');
    expect(googleErrorCode(PlatformException(code: 'network_error', message: '7: ')), '7');
    expect(googleErrorCode(PlatformException(code: 'sign_in_failed')), '');
  });
}
