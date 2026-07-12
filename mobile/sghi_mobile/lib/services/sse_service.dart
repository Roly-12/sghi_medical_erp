import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_service.dart';

/// Événement SSE reçu du backend (voir backend/sghi/sghi/sse.py).
class SseEvent {
  final String type; // "ready" | "message" | "rdv" | "notification" | "heartbeat" | "error" | "close"
  final Map<String, dynamic> data;
  SseEvent(this.type, this.data);
}

/// Client SSE pour Flutter, construit avec Dio (déjà une dépendance du projet,
/// pas de package supplémentaire requis). Contrairement à EventSource dans un
/// navigateur, Dio ne reconnecte pas automatiquement : ce service le fait lui-même
/// avec un backoff simple, ce qui est important sur mobile où le réseau coupe
/// plus souvent (passage en veille, changement wifi/4G, tunnel...).
class SseService {
  final _storage = const FlutterSecureStorage();
  Dio? _dio;
  StreamSubscription? _sub;
  bool _stopped = false;
  int _retryDelaySeconds = 2;

  final _controller = StreamController<SseEvent>.broadcast();
  Stream<SseEvent> get events => _controller.stream;

  Future<void> connect() async {
    // Dio + flux SSE longue durée : non fiable sur Flutter web (XHR / timeout 0).
    if (kIsWeb) return;
    _stopped = false;
    await _connectOnce();
  }

  Future<void> _connectOnce() async {
    if (_stopped) return;
    final api = ApiService();
    // Force la résolution de la bonne base URL (émulateur/LAN/prod) avant de
    // l'utiliser — ApiService ne la résout qu'au premier appel HTTP réel.
    await api.checkHealth();
    final token = await _storage.read(key: 'access_token');
    if (token == null) {
      // Pas connecté : on réessaiera plus tard plutôt que d'échouer définitivement
      // (utile juste après un login, avant que le token soit tout à fait propagé).
      _scheduleReconnect();
      return;
    }

    _dio = Dio(BaseOptions(
      baseUrl: api.activeBaseUrl,
      responseType: ResponseType.stream,
      headers: {'Accept': 'text/event-stream'},
      connectTimeout: const Duration(seconds: 15),
      // Pas de receiveTimeout : le flux reste ouvert volontairement plusieurs minutes.
      receiveTimeout: Duration.zero,
    ));

    try {
      final response = await _dio!.get<ResponseBody>(
        '/events/stream',
        queryParameters: {'token': token},
      );

      _retryDelaySeconds = 2; // connexion réussie : on réinitialise le backoff
      final stream = response.data!.stream;
      var buffer = '';

      _sub = stream.listen(
        (chunk) {
          buffer += utf8.decode(chunk, allowMalformed: true);
          // Les événements SSE sont séparés par une ligne vide ("\n\n").
          while (buffer.contains('\n\n')) {
            final idx = buffer.indexOf('\n\n');
            final rawEvent = buffer.substring(0, idx);
            buffer = buffer.substring(idx + 2);
            _parseAndEmit(rawEvent);
          }
        },
        onError: (e) {
          debugPrint('[SGHI][SSE] erreur de flux: $e');
          _scheduleReconnect();
        },
        onDone: () {
          // Fin volontaire (timeout serveur) ou coupure réseau : on rouvre.
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (e) {
      debugPrint('[SGHI][SSE] échec de connexion: $e');
      _scheduleReconnect();
    }
  }

  void _parseAndEmit(String rawEvent) {
    String? eventType;
    final dataLines = <String>[];
    for (final line in rawEvent.split('\n')) {
      if (line.startsWith('event:')) {
        eventType = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }
    if (eventType == null || dataLines.isEmpty) return;
    try {
      final data = jsonDecode(dataLines.join('\n')) as Map<String, dynamic>;
      _controller.add(SseEvent(eventType, data));
    } catch (e) {
      debugPrint('[SGHI][SSE] payload mal formé pour "$eventType": $e');
    }
  }

  void _scheduleReconnect() {
    if (_stopped) return;
    _sub?.cancel();
    _sub = null;
    final delay = Duration(seconds: _retryDelaySeconds);
    _retryDelaySeconds = (_retryDelaySeconds * 2).clamp(2, 60);
    Future.delayed(delay, () {
      if (!_stopped) _connectOnce();
    });
  }

  void dispose() {
    _stopped = true;
    _sub?.cancel();
    _dio?.close();
    _controller.close();
  }
}
