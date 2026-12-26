import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/dashboard.dart';
import '../services/dashboard_service.dart';

class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._service);
  final DashboardService _service;

  DashboardSnapshot? _snapshot;
  bool _loading = false;
  String? _error;
  int _request = 0;

  DashboardSnapshot? get snapshot => _snapshot;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> refresh() async {
    final request = ++_request;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _service.loadDashboard();
      if (request == _request) _snapshot = result;
    } catch (error) {
      if (request == _request) _error = userMessage(error);
    } finally {
      if (request == _request) {
        _loading = false;
        notifyListeners();
      }
    }
  }
}
