import 'dart:io';

import 'package:dio/dio.dart';

import '../api/client.g.dart';

typedef IssuedSession = ({Session session, String refreshToken});

class SessionApi {
  SessionApi(String baseUrl, {Dio Function()? createDio})
    : origin = _httpsOrigin(baseUrl),
      _createDio = createDio ?? Dio.new;

  static const _cookieName = 'our-money.refresh';
  static const _authPath = '/api/v1/auth';
  static final _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{43}$');

  final String origin;
  final Dio Function() _createDio;

  static String _httpsOrigin(String url) {
    final uri = Uri.parse(url);
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError('The API URL must be an HTTPS origin.');
    }
    return uri.origin;
  }

  static bool validRefreshToken(String token) => _tokenPattern.hasMatch(token);

  Dio client() => _createDio()
    ..options = BaseOptions(
      baseUrl: origin,
      followRedirects: false,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
    );

  Future<AuthOptions> options() => _request((api, _) => api.authOptions());

  Future<IssuedSession> signIn(String idToken) =>
      _exchange((api) => api.google(body: GoogleRequest(idToken: idToken)));

  Future<IssuedSession> reauthenticate(String idToken, String accountId) =>
      _exchange(
        (api) => api.reauthenticateGoogle(
          body: GoogleReauthRequest(
            idToken: idToken,
            expectedUserId: accountId,
          ),
        ),
      );

  Future<IssuedSession> refresh(String token) =>
      _exchange((api) => api.refresh(), token: token);

  Future<void> logout(String token) =>
      _request((api, _) => api.logout(), token: token);

  Future<IssuedSession> _exchange(
    Future<Session> Function(OurMoneyApi) send, {
    String? token,
  }) => _request((api, dio) async {
    List<String>? cookies;
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) {
          cookies = response.headers[HttpHeaders.setCookieHeader];
          handler.next(response);
        },
      ),
    );
    final session = await send(api);
    for (final header in cookies ?? const <String>[]) {
      if (!header.startsWith('$_cookieName=')) continue;
      try {
        final cookie = Cookie.fromSetCookieValue(header);
        if (cookie.secure &&
            cookie.httpOnly &&
            cookie.path == _authPath &&
            validRefreshToken(cookie.value)) {
          return (session: session, refreshToken: cookie.value);
        }
      } on FormatException {
        continue;
      } on HttpException {
        continue;
      }
    }
    throw const FormatException('The server did not issue a refresh cookie.');
  }, token: token);

  Future<T> _request<T>(
    Future<T> Function(OurMoneyApi, Dio) send, {
    String? token,
  }) async {
    final dio = client();
    try {
      if (token != null) {
        if (!validRefreshToken(token)) {
          throw const FormatException('Invalid refresh cookie.');
        }
        dio.options.headers[HttpHeaders.cookieHeader] = '$_cookieName=$token';
      }
      return await send(OurMoneyApi(dio), dio);
    } finally {
      dio.close(force: true);
    }
  }
}
