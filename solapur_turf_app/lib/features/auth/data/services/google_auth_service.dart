import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';

abstract class GoogleAuthService {
  /// Launches native Google account picker and returns the verified Google ID
  /// token, or `null` if the user dismissed the sheet cleanly.
  Future<String?> requestGoogleIdToken();

  Future<void> signOut();
}

class GoogleSignInServiceImpl implements GoogleAuthService {
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final serverClientId = AppConstants.googleServerClientId;
    await GoogleSignIn.instance.initialize(
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    );
    _initialized = true;
  }

  @override
  Future<String?> requestGoogleIdToken() async {
    try {
      await _ensureInitialized();
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const ValidationException(
          'Google Sign-In is not supported on this platform build.',
        );
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw const ValidationException(
          'Google sign-in did not return an ID token. Configure a Google OAuth Web Client ID in Firebase / --dart-define=GOOGLE_SERVER_CLIENT_ID.',
        );
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
          e.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw const ValidationException(
          'Google Sign-In needs Firebase Android SHA-1 & OAuth Web Client ID configured in google-services.json. Use Mobile/Email OTP right now.',
        );
      }
      throw ValidationException(
        e.description ?? 'Google sign-in failed (${e.code.name}).',
      );
    } on PlatformException catch (e) {
      final msg = '${e.code} ${e.message ?? ''}'.toLowerCase();
      if (msg.contains('10') ||
          msg.contains('developer_error') ||
          msg.contains('12500') ||
          msg.contains('configuration')) {
        throw const ValidationException(
          'Google Sign-In needs Firebase Android SHA-1 & OAuth Web Client ID configured in google-services.json. Use Mobile/Email OTP right now.',
        );
      }
      throw ValidationException(e.message ?? 'Google sign-in failed.');
    } catch (e) {
      if (e is AppException) rethrow;
      if (kDebugMode) {
        debugPrint('GoogleSignIn unexpected error: $e');
      }
      throw ValidationException(
        'Could not complete Google sign-in right now. Try Mobile or Email OTP.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Best-effort local Google session cleanup
    }
  }
}

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  return GoogleSignInServiceImpl();
});
