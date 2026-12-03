import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleSignInService {
  final GoogleSignIn _googleSignIn;

  GoogleSignInService({
    List<String> scopes = const ['email', 'profile'],
    String? serverClientId,
  }) : _googleSignIn = GoogleSignIn(
    scopes: scopes,
    serverClientId: serverClientId, // uncomment for ios google sign-in
  );

  Future<String?> signIn() async {
    try {
      // Force account picker by signing out first
      await _googleSignIn.signOut();

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        return null;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      // return googleAuth.idToken;
      _debugLogClaims(googleAuth.idToken);
      return googleAuth.idToken;
    } catch (e) {
      print('GoogleSignInService error: $e');
      rethrow;
    }
  }

  /// Debug builds only: prints the ID token's non-secret claims (never the
  /// token itself) so a backend "Invalid Google token" can be traced — the
  /// backend checks `aud` against its GOOGLE_CLIENT_ID.
  static void _debugLogClaims(String? idToken) {
    if (!kDebugMode) return;
    try {
      if (idToken == null) {
        debugPrint('GoogleSignIn: idToken is NULL on ${Platform.operatingSystem}');
        return;
      }
      final parts = idToken.split('.');
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      ) as Map<String, dynamic>;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      debugPrint('GoogleSignIn claims (${Platform.operatingSystem}): '
          'aud=${payload['aud']} azp=${payload['azp']} iss=${payload['iss']} '
          'iat=${payload['iat']} exp=${payload['exp']} deviceNow=$now '
          'email_verified=${payload['email_verified']}');
    } catch (e) {
      debugPrint('GoogleSignIn: could not decode idToken: $e');
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }

  Future<GoogleSignInAccount?> get currentUser async => _googleSignIn.currentUser;
}