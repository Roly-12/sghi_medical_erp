import 'package:flutter/foundation.dart';

/// État global de connectivité API (bannière web si serveur injoignable).
class ApiStatusService extends ChangeNotifier {
  ApiStatusService._();
  static final instance = ApiStatusService._();

  bool _unreachable = false;
  String? _message;

  bool get unreachable => _unreachable;
  String? get message => _message;

  void setUnreachable({required bool value, String? message}) {
    _unreachable = value;
    _message = message;
    notifyListeners();
  }
}
