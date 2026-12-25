import 'package:google_sign_in/google_sign_in.dart';

abstract interface class GoogleAccount {
  Future<String?> select(String serverClientId);
  Future<void> signOut();
}

class AndroidGoogleAccount implements GoogleAccount {
  Future<void>? _initialized;

  @override
  Future<String?> select(String serverClientId) async {
    final google = GoogleSignIn.instance;
    await (_initialized ??= google.initialize(serverClientId: serverClientId));
    try {
      final account = await google.authenticate();
      return account.authentication.idToken ??
          (throw const FormatException('Google did not issue an ID token.'));
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    if (_initialized != null) await GoogleSignIn.instance.signOut();
  }
}
