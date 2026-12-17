import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/preference_service.dart';

/// ViewModel untuk SplashView: memeriksa sesi token yang tersimpan.
class SplashViewModel extends ChangeNotifier {
  Future<String> resolveInitialRoute() async {
    await Future<void>.delayed(const Duration(seconds: 1));

    final accessToken = await PreferenceService.getAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      return '/login';
    }

    try {
      await AuthService.getCurrentUser(accessToken);
      return '/home';
    } on AuthException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await PreferenceService.removeAccessToken();
        await PreferenceService.removeCachedUser();
      }
      return '/login';
    }
  }
}
