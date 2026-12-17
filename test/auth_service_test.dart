import 'dart:convert';

import 'package:dashboard_mobile/models/user_model.dart';
import 'package:dashboard_mobile/services/auth_service.dart';
import 'package:dashboard_mobile/services/preference_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userJson = {
    'id': 14,
    'name': 'Budi Santoso',
    'email': 'budi@example.com',
    'phone': null,
    'role': 'customer',
    'is_active': true,
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'login sends email and caches the user from the Mola response',
    () async {
      final token = await http.runWithClient(
        () => AuthService.login(
          email: 'budi@example.com',
          password: 'password123',
        ),
        () => MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/login');
          expect(request.headers['Accept'], 'application/json');
          expect(request.headers['api-key'], 'moL@-2026');
          expect(request.headers['Content-Type'], 'application/json');
          expect(jsonDecode(request.body), {
            'email': 'budi@example.com',
            'password': 'password123',
          });
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'token': 'login-token', 'user': userJson},
            }),
            200,
          );
        }),
      );

      expect(token, 'login-token');
      final user = await PreferenceService.getCachedUser();
      expect(user?.name, 'Budi Santoso');
      expect(user?.fullName, 'Budi Santoso');
    },
  );

  test(
    'register sends optional phone and confirmation with JSON headers',
    () async {
      final token = await http.runWithClient(
        () => AuthService.register(
          name: 'Budi Santoso',
          email: 'budi@example.com',
          password: 'password123',
          passwordConfirmation: 'password123',
        ),
        () => MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/register');
          expect(request.headers['Accept'], 'application/json');
          expect(request.headers['api-key'], 'moL@-2026');
          expect(jsonDecode(request.body), {
            'name': 'Budi Santoso',
            'email': 'budi@example.com',
            'phone': null,
            'password': 'password123',
            'password_confirmation': 'password123',
          });
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'token': 'register-token', 'user': userJson},
            }),
            201,
          );
        }),
      );

      expect(token, 'register-token');
      expect(
        (await PreferenceService.getCachedUser())?.email,
        'budi@example.com',
      );
    },
  );

  test(
    'profile validation and logout use bearer auth and clear session',
    () async {
      await PreferenceService.saveAccessToken('saved-token');
      await PreferenceService.saveCachedUser(UserModel.fromJson(userJson));

      var requestCount = 0;
      await http.runWithClient(
        () async {
          final user = await AuthService.getCurrentUser('profile-token');
          expect(user.isAdmin, isFalse);
          await AuthService.logout();
        },
        () => MockClient((request) async {
          expect(request.headers['Accept'], 'application/json');
          expect(request.headers['api-key'], 'moL@-2026');
          expect(request.headers['Authorization'], startsWith('Bearer '));

          if (request.url.path == '/api/profile') {
            expect(request.method, 'GET');
            expect(request.headers['Authorization'], 'Bearer profile-token');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'user': userJson, 'profile': {}},
              }),
              200,
            );
          }

          expect(request.url.path, '/api/logout');
          expect(request.method, 'POST');
          expect(request.headers['Authorization'], 'Bearer saved-token');
          requestCount++;
          return http.Response(
            jsonEncode({'success': true, 'message': 'Logout berhasil.'}),
            200,
          );
        }),
      );

      expect(requestCount, 1);
      expect(await PreferenceService.getAccessToken(), isNull);
      expect(await PreferenceService.getCachedUser(), isNull);
    },
  );
}
