import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/preference_service.dart';

class RegisterViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<bool> register({
    required String name,
    required String email,
    String? phone,
    required String password,
    required String passwordConfirmation,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final accessToken = await AuthService.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      await PreferenceService.saveAccessToken(accessToken);
      return true;
    } on AuthException catch (error) {
      _errorMessage = 'Registrasi gagal: ${error.message}';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
