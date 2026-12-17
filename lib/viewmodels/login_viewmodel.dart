import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/preference_service.dart';

/// ViewModel untuk LoginView: mengelola autentikasi dan state form login.
class LoginViewModel extends ChangeNotifier {
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  bool get obscurePassword => _obscurePassword;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void toggleObscurePassword() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final accessToken = await AuthService.login(
        username: username.trim(),
        password: password,
      );
      await PreferenceService.saveAccessToken(accessToken);
      return true;
    } on AuthException catch (error) {
      _errorMessage = 'Login gagal: ${error.message}';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
