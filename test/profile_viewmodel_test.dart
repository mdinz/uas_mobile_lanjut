import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dashboard_mobile/services/preference_service.dart';
import 'package:dashboard_mobile/viewmodels/profile_viewmodel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ProfileViewModel fetches and updates Mola Store profile', () async {
    await PreferenceService.saveAccessToken('test-token');

    final mockClient = MockClient((request) async {
      expect(request.headers['api-key'], 'moL@-2026');
      expect(request.headers['Authorization'], 'Bearer test-token');

      if (request.method == 'GET' && request.url.path == '/api/profile') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'user': {
                'id': 1,
                'name': 'Admin Toko',
                'email': 'admin@tokodemo.test',
                'phone': '08123',
                'role': 'admin',
              },
              'profile': {
                'address': 'Jl. Mawar',
                'city': 'Bandar Lampung',
              },
            },
          }),
          200,
        );
      }

      if (request.method == 'PUT' && request.url.path == '/api/profile') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'user': {
                'id': 1,
                'name': 'Admin Baru',
                'email': 'admin@tokodemo.test',
                'phone': '08999',
                'role': 'admin',
              },
              'profile': {
                'address': 'Jl. Melati',
                'city': 'Jakarta',
              },
            },
          }),
          200,
        );
      }

      return http.Response('Unexpected', 500);
    });

    final vm = ProfileViewModel();
    final redirect = await vm.init(client: mockClient);
    expect(redirect, isNull);
    expect(vm.name, 'Admin Toko');
    expect(vm.isAdmin, isTrue);
    expect(vm.city, 'Bandar Lampung');

    await vm.updateProfile(
      name: 'Admin Baru',
      email: 'admin@tokodemo.test',
      phone: '08999',
      address: 'Jl. Melati',
      city: 'Jakarta',
      client: mockClient,
    );
    expect(vm.name, 'Admin Baru');
    expect(vm.phone, '08999');
    expect(vm.city, 'Jakarta');
  });
}
