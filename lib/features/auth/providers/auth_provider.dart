import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../../../services/storage_service.dart';
import '../../farms/repositories/farm_repository.dart';
import '../../../services/database/app_database.dart';

enum AuthStatus { checking, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final StorageService _storage = StorageService();

  final FarmRepository _farmRepo = FarmRepository();

  AuthStatus _status = AuthStatus.checking;
  AuthStatus get status => _status;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  Farm? _currentFarm;
  Farm? get currentFarm => _currentFarm;

  AuthProvider() {
    checkAuthStatus();
  }

  Future<void> checkAuthStatus() async {
    final token = await _storage.getToken();
    if (token != null) {
      await _loadUserFarms();
    } else {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _status = AuthStatus.checking;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.login(email, password);

      await _loadUserFarms();

      notifyListeners();

      return true;
    } catch (e) {
      _status = AuthStatus.unauthenticated;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> _loadUserFarms() async {
    try {
      final farms = await _farmRepo.getFarms();

      if (farms.isNotEmpty) {
        _currentFarm = farms.first;
        _status = AuthStatus.authenticated;
      } else {
        _errorMessage = "No tienes ninguna finca asignada.";
        _status = AuthStatus.unauthenticated;
      }
    } catch (e) {
      print("⚠️ Modo Offline al iniciar sesión: $e");
      final localFarms = await _farmRepo.getFarms();

      if (localFarms.isNotEmpty) {
        _currentFarm = localFarms.first;
        _status = AuthStatus.authenticated;
      } else {
        _errorMessage = "Conéctate a internet para tu primer inicio de sesión.";
        _status = AuthStatus.unauthenticated;
        await _storage.deleteToken();
      }
    }
  }

  void logout() async {
    await _storage.deleteToken();
    _currentFarm = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();

    _authService.logout().catchError((e) {
      print("no se respondió al logout, pero no importa, ya salimos: $e");
    });
  }
}
