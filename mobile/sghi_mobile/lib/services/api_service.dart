import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';
import 'auth_service.dart';
import 'storage_service.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  static String get baseUrl => ApiConfig.baseUrl;

  late final Dio _dio;
  String? _resolvedBase;
  bool _resolutionAttempted = false;
  final _storage = const FlutterSecureStorage();
  final _storageService = StorageService();

  /// URL réellement utilisée — jamais affichée à l'utilisateur.
  String get activeBaseUrl => _resolvedBase ?? baseUrl;

  List<String> get _baseUrlCandidates {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) return [ApiConfig.baseUrl];
    // Web + production : une seule URL (pas de scan LAN / émulateur).
    if (kIsWeb || kReleaseMode) return [ApiConfig.baseUrl];
    final seen = <String>{};
    final out = <String>[];
    void add(String raw) {
      final n = ApiConfig.normalize(raw);
      if (seen.add(n)) out.add(n);
    }
    add(ApiConfig.baseUrl);
    if (!kIsWeb) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        add('http://10.0.2.2:8000/api/v1');
      }
      add('http://${ApiConfig.lanHost}:8000/api/v1');
    }
    return out;
  }

  Future<bool> probeHealth([String? root]) async {
    final target = root ?? activeBaseUrl;
    final prev = _dio.options.baseUrl;
    _dio.options.baseUrl = target;
    try {
      final response = await _dio.get(
        '/health',
        options: Options(
          connectTimeout: const Duration(seconds: 4),
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      final data = response.data;
      return data is Map
          ? (data['status'] == 'ok' || data['database'] == 'online')
          : response.statusCode == 200;
    } catch (_) {
      return false;
    } finally {
      _dio.options.baseUrl = prev;
    }
  }

  void _pinResolvedBase(String root) {
    if (_resolvedBase != null) return;
    _resolvedBase = root;
    _dio.options.baseUrl = root;
    if (kDebugMode) debugPrint('[SGHI] API connectée');
  }

  Future<void> _resolveWorkingBase({bool force = false}) async {
    if (!force && (_resolvedBase != null || _resolutionAttempted)) return;
    if (force) {
      _resolutionAttempted = false;
      _resolvedBase = null;
    }
    _resolutionAttempted = true;
    for (final root in _baseUrlCandidates) {
      if (await probeHealth(root)) {
        _pinResolvedBase(root);
        return;
      }
    }
    _dio.options.baseUrl = baseUrl;
    throw StateError('API injoignable');
  }

  /// Efface une ancienne URL API mémorisée (config dev retirée de l'UI).
  static Future<void> purgeLegacyStoredApiUrl() async {
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: 'api_base_url');
    } catch (_) {}
  }

  /// Après un POST réussi (login/MFA), garde la même base que la connexion.
  void _pinBaseFromLastRequest() {
    _pinResolvedBase(_dio.options.baseUrl);
  }

  ApiService._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        // 401/403 renvoient un JSON { success, error } — ne pas lever d'exception
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'access_token');
          if (token != null) options.headers['Authorization'] = 'Bearer $token';
          return handler.next(options);
        },
      ),
    );
  }

  static Future<Map<String, String>> authHeaders() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'access_token');
    return token != null ? {'Authorization': 'Bearer $token'} : {};
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return data as Map<String, dynamic>;
    return {'success': false, 'error': 'Réponse serveur invalide'};
  }

  /// Masque tracebacks HTML / Django — message lisible pour l'utilisateur.
  String _userFacingError(
    Object? raw, {
    String fallback = 'Une erreur est survenue. Réessayez.',
  }) {
    if (raw == null) return fallback;
    final msg = raw.toString().trim();
    if (msg.isEmpty) return fallback;
    if (msg.contains('Traceback') ||
        msg.contains('django.') ||
        msg.contains('IntegrityError') ||
        msg.contains('<!DOCTYPE') ||
        msg.contains('<html') ||
        msg.length > 240) {
      return fallback;
    }
    return msg;
  }

  Map<String, dynamic> _dioErrorMap(DioException e) {
    if (e.response?.statusCode != null && e.response!.statusCode! >= 500) {
      return {'success': false, 'error': 'Erreur serveur. Réessayez plus tard.'};
    }
    final data = e.response?.data;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      if (map['error'] != null) {
        map['error'] = _userFacingError(map['error']);
      } else if (map['detail'] != null) {
        map['error'] = _userFacingError(map['detail']);
      }
      return map;
    }
    if (data is String && data.isNotEmpty) {
      return {'success': false, 'error': _userFacingError(data)};
    }
    return {
      'success': false,
      'error': _networkErrorMessage(e),
    };
  }

  String _networkErrorMessage(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Délai dépassé. Vérifiez votre connexion et réessayez.';
      case DioExceptionType.connectionError:
        if (kIsWeb) {
          return 'Serveur inaccessible. Lancez Django sur http://127.0.0.1:8000 avec DEBUG=True (CORS Flutter web).';
        }
        return 'Serveur inaccessible. Vérifiez le réseau ou réessayez plus tard.';
      case DioExceptionType.badCertificate:
        return 'Connexion sécurisée impossible. Contactez l\'administrateur.';
      default:
        return 'Connexion impossible. Vérifiez le réseau et réessayez.';
    }
  }

  List<Map<String, dynamic>> _unwrapList(dynamic data) {
    if (data is List) {
      return data.cast<Map<String, dynamic>>();
    }
    if (data is Map) {
      if (data['items'] is List) {
        return (data['items'] as List).cast<Map<String, dynamic>>();
      }
      if (data['factures'] is List) {
        return (data['factures'] as List).cast<Map<String, dynamic>>();
      }
      if (data['prescriptions'] is List) {
        return (data['prescriptions'] as List).cast<Map<String, dynamic>>();
      }
    }
    return [];
  }

  Future<Map<String, dynamic>> login(
    String username,
    String password, {
    bool staff = false,
  }) async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.post(
        '/login',
        data: {
          'username': username.trim(),
          'password': password,
          'staff': staff,
        },
      );
      if (response.statusCode != null && response.statusCode! < 500) {
        _pinBaseFromLastRequest();
      }
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> verifyMFA(String email, String code) async {
    await _resolveWorkingBase();
    final emailNorm = email.trim().toLowerCase();
    final codeNorm = code.trim();
    try {
      final response = await _dio.post(
        '/verify-mfa',
        data: {'email': emailNorm, 'code': codeNorm},
      );
      _pinBaseFromLastRequest();
      final body = _asMap(response.data);
      if (response.statusCode == 401 || body['success'] == false) {
        return {
          'success': false,
          'error': body['error']?.toString() ?? 'Code invalide ou expiré',
        };
      }
      return body;
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> resendMFA(String email) async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.post(
        '/send-mfa',
        data: {'email': email.trim().toLowerCase()},
      );
      _pinBaseFromLastRequest();
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> forgotPassword(String username) async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.post(
        '/auth/forgot-password',
        data: {'username': username.trim()},
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> resetPassword(String token, String newPassword) async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.post(
        '/auth/reset-password',
        data: {'token': token, 'new_password': newPassword},
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<bool> getNeedsSetup() async {
    await _resolveWorkingBase(force: true);
    final response = await _dio.get('/setup/status');
    final map = _asMap(response.data);
    return map['needs_setup'] == true;
  }

  Future<Map<String, dynamic>> bootstrapSetup({
    required String email,
    required String password,
    required String nom,
    required String prenom,
  }) async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.post(
        '/setup/bootstrap',
        data: {
          'email': email.trim(),
          'password': password,
          'nom': nom,
          'prenom': prenom,
        },
      );
      if (response.statusCode != null && response.statusCode! < 500) {
        _pinBaseFromLastRequest();
      }
      final body = _asMap(response.data);
      if (response.statusCode != null && response.statusCode! >= 400) {
        return {
          'success': false,
          'error': body['detail']?.toString() ?? body['error']?.toString() ?? 'Installation impossible',
        };
      }
      return body..putIfAbsent('success', () => true);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<void> ackCredentialsPopup() async {
    try {
      await _dio.post('/auth/ack-credentials-popup');
    } catch (_) {}
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await _dio.get('/me');
    return response.data as Map<String, dynamic>;
  }

  Future<void> registerPushToken(
    String token, {
    String platform = 'android',
  }) async {
    try {
      await _dio.post(
        '/mobile/push/register',
        data: {'token': token, 'platform': platform},
      );
    } catch (_) {
      await _dio.post(
        '/sync/push',
        data: {
          'action': 'register_token',
          'token': token,
          'platform': platform,
        },
      );
    }
  }

  Future<List<Map<String, dynamic>>> getPendingPush() async {
    try {
      final response = await _dio.get('/mobile/push/pending');
      return _unwrapList(response.data);
    } catch (_) {
      return [];
    }
  }

  Future<void> syncData() async {
    if (await AuthService.isPatient()) return;
    try {
      final patientsResponse = await _dio.get(
        '/patients',
        queryParameters: {'page': 1, 'page_size': 500},
      );
      await _storageService.savePatients(_unwrapList(patientsResponse.data));
      final hospitsResponse = await _dio.get('/hospitalisations/actives');
      final hospData = hospitsResponse.data;
      await _storageService.saveHospitalisations(
        hospData is List
            ? hospData as List<Map<String, dynamic>>
            : _unwrapList(hospData),
      );
      final examensResponse = await _dio.get('/laboratory/examens');
      await _storageService.saveExamens(_unwrapList(examensResponse.data));
    } catch (e) {
      debugPrint('Erreur sync: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getDashboardStats() async {
    try {
      final response = await _dio.get('/dashboard/stats');
      return [response.data as Map<String, dynamic>];
    } catch (e) {
      return [await _storageService.getLocalStats()];
    }
  }

  Future<Map<String, dynamic>> registerPatient(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _dio.post('/register/patient', data: data);
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      final d = e.response?.data;
      if (d is Map) return d as Map<String, dynamic>;
      return {'success': false, 'error': e.message};
    }
  }

  Future<List<Map<String, dynamic>>> getHospitalisations() async {
    final response = await _dio.get('/hospitalisations');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getFactures() async {
    final response = await _dio.get('/billing/factures');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> getFacturesStats() async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.get('/billing/factures/stats');
      return _asMap(response.data);
    } catch (_) {
      return {'en_attente': 0};
    }
  }

  Future<Map<String, dynamic>> getMesStatistiques() async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.get('/statistiques/mes-statistiques');
      if (response.statusCode == 403) {
        return {'nb_consultations': 0, 'nb_rdv': 0, 'nb_examens': 0};
      }
      return _asMap(response.data);
    } catch (_) {
      return {'nb_consultations': 0, 'nb_rdv': 0, 'nb_examens': 0};
    }
  }

  Future<void> pushSyncOperation(
    String entityType,
    String operation,
    dynamic data,
  ) async {
    await _dio.post('/sync/push', data: {
      'entity_type': entityType,
      'operation': operation,
      'data': data,
    });
  }

  Future<List<Map<String, dynamic>>> getLits() async {
    final response = await _dio.get('/lits');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getPatients({
    int page = 1,
    int pageSize = 200,
  }) async {
    final response = await _dio.get(
      '/patients',
      queryParameters: {'page': page, 'page_size': pageSize},
    );
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getExamens() async {
    final response = await _dio.get('/laboratory/examens');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getExamensEnAttente() async {
    final response = await _dio.get('/laboratory/examens/en-attente');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> validerExamenBiologiste(int examenId) async {
    final response = await _dio.post('/laboratory/examens/$examenId/valider-biologiste');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getLaborantinSamples() async {
    final response = await _dio.get('/laborantin/samples');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getJournalComptable() async {
    final response = await _dio.get('/billing/journal');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getExamensPatient(int patientId) async {
    final response = await _dio.get('/laboratory/examens/patient/$patientId');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> getPatientById(String id) async {
    final response = await _dio.get('/patients/$id');
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getPatientByUuid(String uuid) async {
    final response = await _dio.get('/patients/by-uuid/$uuid');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getPublicPharmacyProducts() async {
    final response = await _dio.get('/public/pharmacie/produits');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createPharmacyOrder({
    required List<Map<String, dynamic>> lignes,
    String notes = '',
  }) async {
    final response = await _dio.post(
      '/public/pharmacie/commandes',
      data: {'lignes': lignes, 'notes': notes},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getMesCommandes() async {
    final response = await _dio.get('/public/pharmacie/commandes/mes');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getMesExamensLabo() async {
    final response = await _dio.get('/public/examens/mes');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> getFacture(int factureId) async {
    final response = await _dio.get('/billing/factures/$factureId');
    return response.data as Map<String, dynamic>;
  }

  String getFacturePdfPath(int factureId) => '/billing/factures/$factureId/pdf';
  String getExamenPdfPath(int examenId) => '/laboratory/examens/$examenId/pdf';

  String getExamenPdfUrl(int examenId) {
    final root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return '$root${getExamenPdfPath(examenId)}';
  }

  Future<bool> checkHealth() async {
    await _resolveWorkingBase();
    return _resolvedBase != null;
  }

  /// Annuaire médecins — même source que le web (`/public/medecins`).
  Future<List<Map<String, dynamic>>> getPublicDoctors({
    String? specialite,
  }) async {
    return getDoctorsAnnuaire(specialite: specialite);
  }

  Future<List<Map<String, dynamic>>> getDoctorsAnnuaire({
    String? specialite,
  }) async {
    DioException? lastError;
    await _resolveWorkingBase();
    try {
      final response = await _dio.get(
        '/public/medecins',
        queryParameters: specialite != null ? {'specialite': specialite} : null,
      );
      final list = _unwrapList(response.data);
      if (response.statusCode == 200) return list;
    } on DioException catch (e) {
      lastError = e;
      debugPrint(
        '[SGHI] GET /public/medecins → ${e.response?.statusCode} ${e.message}',
      );
    }

    // Secours : personnel connecté → liste staff (admin unique)
    try {
      final token = await _storage.read(key: 'access_token');
      if (token?.isNotEmpty ?? false) {
        final staff = await getMedecinsStaff();
        if (staff.isNotEmpty) return staff;
      }
    } catch (e) {
      debugPrint('[SGHI] GET /medecins staff fallback: $e');
    }

    if (lastError != null) {
      throw Exception('Connexion au serveur impossible. Vérifiez le réseau.');
    }
    return [];
  }

  Future<List<String>> getMedecinCreneaux(int medecinId, String date) async {
    final response = await _dio.get(
      '/public/medecins/$medecinId/creneaux',
      queryParameters: {'date': date},
    );
    final data = response.data;
    if (data is Map) {
      final slots = data['creneaux'] ?? data['slots'];
      if (slots is List) return slots.cast<String>();
    }
    return [];
  }

  Future<Map<String, dynamic>> createRendezVous(
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.post('/public/rendez-vous', data: data);
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getMesRendezVous() async {
    final response = await _dio.get('/public/rendez-vous/mes');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getConversations() async {
    final response = await _dio.get('/mobile/conversations');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> creerConversation(
    int medecinId, {
    String sujet = 'Question médicale',
  }) async {
    final response = await _dio.post(
      '/mobile/conversations',
      queryParameters: {'medecin_id': medecinId, 'sujet': sujet},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> envoyerMessage(
    int conversationId,
    String contenu,
  ) async {
    final response = await _dio.post(
      '/mobile/conversations/message',
      data: {'conversation_id': conversationId, 'contenu': contenu},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getMessages(int conversationId) async {
    final response = await _dio.get(
      '/mobile/conversations/$conversationId/messages',
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> affecterExamen(int examenId) async {
    final response = await _dio.post(
      '/laboratory/examens/$examenId/affectation',
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> publierExamen(int examenId) async {
    final response = await _dio.post('/laboratory/examens/$examenId/publier');
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> initiatePayment({
    required String method,
    required String phoneNumber,
    required double amount,
    int? factureId,
    String? codeConfirmation,
    Map<String, dynamic>? paymentDetails,
  }) async {
    final modeMap = {
      'mtn': 'MTN',
      'airtel': 'AIRTEL',
      'orange': 'ORANGE',
      'card': 'CARTE',
      'carte': 'CARTE',
      'especes': 'ESPECES',
      'cash': 'ESPECES',
      'virement': 'VIREMENT',
      'mobile': 'MOBILE',
    };
    final mode = modeMap[method.toLowerCase()] ?? method.toUpperCase();
    final response = await _dio.post(
      '/billing/paiements',
      data: {
        'facture_id': factureId,
        'mode_paiement': mode,
        'montant': amount,
        'reference': phoneNumber.isNotEmpty ? phoneNumber : mode,
        if (codeConfirmation != null && codeConfirmation.isNotEmpty)
          'code_confirmation': codeConfirmation,
        if (paymentDetails != null && paymentDetails.isNotEmpty)
          'payment_details': paymentDetails,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> checkPaymentStatus(int? factureId) async {
    if (factureId == null) return {'paid': false};
    final response = await _dio.get('/billing/factures/$factureId');
    final facture = response.data as Map<String, dynamic>;
    return {'paid': facture['statut'] == 'PAYEE'};
  }

  Future<void> syncPendingOperation(Map<String, dynamic> op) async {
    final data = op['data'] is String
        ? jsonDecode(op['data'] as String)
        : op['data'];
    if (op['entity'] == 'patient' && data is Map<String, dynamic>) {
      await _dio.post('/sync/push', data: {'entity': 'patient', 'data': data});
    }
  }

  // ——— Staff ERP (parité web) ———

  Future<List<Map<String, dynamic>>> getStaffRendezVous({
    String? statut,
  }) async {
    final response = await _dio.get(
      '/agenda/rendez-vous',
      queryParameters: statut != null ? {'statut': statut} : null,
    );
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> staffRdvAction(int rdvId, String action) async {
    final response = await _dio.post('/agenda/rendez-vous/$rdvId/$action');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getStaffCommandesPharma({
    String? statut,
  }) async {
    final response = await _dio.get(
      '/pharmacy/commandes-patients',
      queryParameters: statut != null ? {'statut': statut} : null,
    );
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> staffConfirmerCommande(int id) async {
    final response = await _dio.post(
      '/pharmacy/commandes-patients/$id/confirmer',
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> staffAnnulerCommande(
    int id,
    String motif,
  ) async {
    final response = await _dio.post(
      '/pharmacy/commandes-patients/$id/annuler',
      data: {'motif': motif},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> staffFacturerCommande(int id) async {
    final response = await _dio.post(
      '/pharmacy/commandes-patients/$id/facturer',
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> occuperLit(int litId) async {
    await _dio.put('/lits/$litId/occuper');
  }

  Future<void> libererLit(int litId) async {
    await _dio.put('/lits/$litId/liberer');
  }

  Future<Map<String, dynamic>> sortieHospitalisation(int id) async {
    final response = await _dio.post('/hospitalisations/$id/sortie');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getConsultations({int page = 1, int pageSize = 50}) async {
    final response = await _dio.get(
      '/consultations',
      queryParameters: {'page': page, 'page_size': pageSize},
    );
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getPrescriptionsStaff({int page = 1, int pageSize = 50}) async {
    final response = await _dio.get(
      '/clinical/prescriptions',
      queryParameters: {'page': page, 'page_size': pageSize},
    );
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getMedecinsStaff() async {
    final response = await _dio.get('/medecins');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> getReportsSummary() async {
    final response = await _dio.get('/reports/summary');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getNotificationsStaff() async {
    final response = await _dio.get('/notifications');
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getAuditLogs({int limit = 50}) async {
    final response = await _dio.get(
      '/audit-logs',
      queryParameters: {'limit': limit},
    );
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getAdminUsers() async {
    final response = await _dio.get('/admin/users');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createAdminUser(Map<String, dynamic> data) async {
    try {
      final response = await _dio.post('/admin/users', data: data);
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> updateAdminUser(int id, Map<String, dynamic> data) async {
    try {
      final response = await _dio.patch('/admin/users/$id', data: data);
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> deleteAdminUser(int id) async {
    try {
      final response = await _dio.delete('/admin/users/$id');
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<List<Map<String, dynamic>>> getPasswordRequests({String status = 'pending'}) async {
    final response = await _dio.get(
      '/admin/password-requests',
      queryParameters: {'status': status},
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> resolvePasswordRequest(int id, Map<String, dynamic> data) async {
    try {
      final response = await _dio.post('/admin/password-requests/$id/resolve', data: data);
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> createPatient(Map<String, dynamic> data) async {
    try {
      final response = await _dio.post('/patients', data: data);
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> updatePatient(
    int id,
    Map<String, dynamic> data, {
    int? version,
  }) async {
    try {
      final response = await _dio.put(
        '/patients/$id',
        data: data,
        queryParameters: version != null ? {'version': version} : null,
      );
      if (response.statusCode == 409) {
        return _asMap(response.data);
      }
      return _asMap(response.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        return _asMap(e.response?.data);
      }
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> deletePatient(int id) async {
    try {
      final response = await _dio.delete('/patients/$id');
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> getParametresSite() async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.get('/parametres');
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<Map<String, dynamic>> updateParametresSite(Map<String, dynamic> data) async {
    final response = await _dio.put('/parametres', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> uploadSiteLogo(List<int> bytes, {String filename = 'logo.png'}) async {
    final formData = FormData.fromMap({
      'logo': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final response = await _dio.post('/parametres/logo', data: formData);
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getPharmacyProducts({int page = 1, int pageSize = 100}) async {
    final response = await _dio.get(
      '/pharmacy/produits',
      queryParameters: {'page': page, 'page_size': pageSize},
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createPharmacyProduct(Map<String, dynamic> data) async {
    final response = await _dio.post('/pharmacy/produits', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> updatePharmacyProduct(int id, Map<String, dynamic> data) async {
    final response = await _dio.put('/pharmacy/produits/$id', data: data);
    return _asMap(response.data);
  }

  Future<void> deletePharmacyProduct(int id) async {
    await _dio.delete('/pharmacy/produits/$id');
  }

  Future<Map<String, dynamic>> createPharmacyMovement(Map<String, dynamic> data) async {
    final response = await _dio.post('/pharmacy/mouvement', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> createPharmacySupplier(Map<String, dynamic> data) async {
    final response = await _dio.post('/pharmacy/fournisseurs', data: data);
    return _asMap(response.data);
  }

  Future<void> deletePharmacySupplier(int id) async {
    await _dio.delete('/pharmacy/fournisseurs/$id');
  }

  Future<Map<String, dynamic>> createBatiment(Map<String, dynamic> data) async {
    final response = await _dio.post('/batiments', data: data);
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getServices() async {
    final response = await _dio.get('/services');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createService(Map<String, dynamic> data) async {
    final response = await _dio.post('/services', data: data);
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getChambres() async {
    final response = await _dio.get('/chambres');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createChambre(Map<String, dynamic> data) async {
    final response = await _dio.post('/chambres', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> createLit(Map<String, dynamic> data) async {
    final response = await _dio.post('/lits', data: data);
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getPlanning({int page = 1, int pageSize = 50}) async {
    final response = await _dio.get(
      '/rh/planning',
      queryParameters: {'page': page, 'page_size': pageSize},
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createDoctorAccount(Map<String, dynamic> data) async {
    final response = await _dio.post('/medecins/compte', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> updateDoctor(int id, Map<String, dynamic> data) async {
    final response = await _dio.put('/medecins/$id', data: data);
    return _asMap(response.data);
  }

  Future<void> deleteDoctor(int id) async {
    await _dio.delete('/medecins/$id');
  }

  Future<Map<String, dynamic>> saisirConstantes(Map<String, dynamic> data) async {
    final response = await _dio.post('/infirmerie/constantes', data: data);
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getConstantesPatient(int patientId) async {
    final response = await _dio.get('/infirmerie/constantes/patient/$patientId');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> getTendancesConstantes(int patientId) async {
    final response = await _dio.get('/infirmerie/constantes/patient/$patientId/tendances');
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> creerPlanSoin(Map<String, dynamic> data) async {
    final response = await _dio.post('/infirmerie/plans-soin', data: data);
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getStaffConsultations({
    String? statut,
  }) async {
    final queryParameters = statut != null ? {'statut': statut} : null;
    final response = await _dio.get(
      '/consultations',
      queryParameters: queryParameters,
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> closeConsultation(int consultationId) async {
    final response = await _dio.post('/consultations/$consultationId/cloturer');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getStaffPrescriptions({
    String? statut,
  }) async {
    final queryParameters = statut != null ? {'statut': statut} : null;
    final response = await _dio.get(
      '/clinical/prescriptions',
      queryParameters: queryParameters,
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> validatePrescription(int prescriptionId) async {
    final response = await _dio.post('/clinical/prescriptions/$prescriptionId/valider');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getStaffPharmacyOrders({
    String? statut,
  }) async {
    final queryParameters = statut != null ? {'statut': statut} : null;
    final response = await _dio.get(
      '/pharmacy/commandes-patients',
      queryParameters: queryParameters,
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> confirmPharmacyOrder(int orderId) async {
    final response = await _dio.post(
      '/pharmacy/commandes-patients/$orderId/confirmer',
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> cancelPharmacyOrder(
    int orderId, {
    String? motif,
  }) async {
    final response = await _dio.post(
      '/pharmacy/commandes-patients/$orderId/annuler',
      data: {'motif': motif},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final response = await _dio.get('/mobile/notifications');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getPharmacyMovements() async {
    final response = await _dio.get('/pharmacy/mouvements');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getPharmacySuppliers() async {
    final response = await _dio.get('/pharmacy/fournisseurs');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getBatiments() async {
    final response = await _dio.get('/batiments');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getAlertesDosesOmises() async {
    final response = await _dio.get('/infirmerie/alertes/doses-omises');
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getPersonnel() async {
    final response = await _dio.get('/rh/personnel');
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getMesPlansSoin() async {
    final response = await _dio.get('/mobile/mes/plans-soin');
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<Map<String, dynamic>> getMesConstantesTendances() async {
    final response = await _dio.get('/mobile/mes/constantes/tendances');
    return response.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getMesRappelsMedicaments() async {
    final response = await _dio.get('/mobile/mes/rappels-medicaments');
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<Map<String, dynamic>> creerRappelMedicament(
    String libelle,
    String heureRappel,
  ) async {
    final response = await _dio.post(
      '/mobile/rappels-medicaments',
      queryParameters: {'libelle': libelle, 'heure_rappel': heureRappel},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> supprimerRappelMedicament(int id) async {
    await _dio.delete('/mobile/rappels-medicaments/$id');
  }

  Future<List<Map<String, dynamic>>> getMesSuiviPostOp() async {
    final response = await _dio.get('/mobile/mes/suivi-post-op');
    if (response.statusCode == 403) return [];
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<Map<String, dynamic>> creerSuiviPostOp(
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.post('/mobile/mes/suivi-post-op', data: data);
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getHospitalisationRecentePostOp() async {
    final response = await _dio.get('/mobile/mes/hospitalisation-recente');
    if (response.statusCode == 403) return {};
    final data = response.data;
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }

  Future<Map<String, dynamic>> sendContactMessage(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _dio.post('/public/contact', data: data);
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      final d = e.response?.data;
      if (d is Map) return d as Map<String, dynamic>;
      return {'success': false, 'error': e.message};
    }
  }

  Future<List<Map<String, dynamic>>> getRendezVousPrioritaires() async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.get('/medecin/rendez-vous-prioritaires');
      return _unwrapList(response.data);
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> getPharmacyProductsStats() async {
    try {
      final response = await _dio.get('/pharmacy/produits/stats');
      return _asMap(response.data);
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> getExamensStats() async {
    try {
      final response = await _dio.get('/laboratory/examens/stats');
      return _asMap(response.data);
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getExamensAValider() async {
    try {
      final response = await _dio.get('/laboratory/examens/a-valider');
      return _unwrapList(response.data);
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> getLaborantinKPIs() async {
    try {
      final response = await _dio.get('/laborantin/dashboard/kpis');
      return _asMap(response.data);
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getPaiementsRecents({int limit = 10}) async {
    try {
      final response = await _dio.get(
        '/billing/paiements/recents',
        queryParameters: {'limit': limit},
      );
      return _unwrapList(response.data);
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getActiveHospitalisations() async {
    try {
      final response = await _dio.get('/hospitalisations/actives');
      return _unwrapList(response.data);
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    try {
      final response = await _dio.put('/profile', data: data);
      return _asMap(response.data);
    } catch (_) {
      final response = await _dio.patch('/me', data: data);
      return _asMap(response.data);
    }
  }

  Future<Map<String, dynamic>> uploadProfilePhoto(List<int> bytes, {String filename = 'photo.jpg'}) async {
    final formData = FormData.fromMap({
      'photo': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final response = await _dio.post('/profile/photo', data: formData);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> getMobileMoneyAccount() async {
    try {
      final response = await _dio.get('/patient/mobile-money-account');
      return _asMap(response.data);
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> saveMobileMoneyAccount(Map<String, dynamic> data) async {
    final response = await _dio.post('/patient/mobile-money-account', data: data);
    return _asMap(response.data);
  }

  Future<int> getPatientsTotal() async {
    try {
      final response = await _dio.get('/patients', queryParameters: {'page': 1, 'page_size': 1});
      final data = response.data;
      if (data is Map && data['total'] != null) return (data['total'] as num).toInt();
      return _unwrapList(data).length;
    } catch (_) {
      return 0;
    }
  }

  Future<Map<String, dynamic>> getStatistiquesRole(String role) async {
    try {
      final response = await _dio.get('/statistiques/role/$role');
      return _asMap(response.data);
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> saisirResultatExamen(
    int examenId, {
    required String resultat,
    String commentaire = '',
  }) async {
    final response = await _dio.post(
      '/laboratory/examens/$examenId/resultats',
      data: {'resultat': resultat, 'commentaire': commentaire},
    );
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getUrgentValidations() async {
    try {
      final response = await _dio.get('/laborantin/dashboard/urgent-validations');
      return _unwrapList(response.data);
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getRecentLaboratoryOrders({int limit = 20}) async {
    try {
      final response = await _dio.get(
        '/laborantin/dashboard/recent-orders',
        queryParameters: {'limit': limit},
      );
      return _unwrapList(response.data);
    } catch (_) {
      return [];
    }
  }

  // ——— Parité frontend (CRUD métier) ———

  Future<List<Map<String, dynamic>>> getDoctors() => getMedecinsStaff();

  Future<List<Map<String, dynamic>>> searchCIM10(String q) async {
    if (q.trim().length < 2) return [];
    final response = await _dio.get(
      '/consultations/cim10',
      queryParameters: {'q': q.trim()},
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createConsultation(Map<String, dynamic> data) async {
    final response = await _dio.post('/consultations', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> createPrescription(Map<String, dynamic> data) async {
    final response = await _dio.post('/clinical/prescriptions', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> signerPrescription(
    int id, {
    Map<String, dynamic>? payload,
  }) async {
    final response = await _dio.post(
      '/clinical/prescriptions/$id/signer',
      data: payload ?? {},
    );
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getAvailableBeds() async {
    final response = await _dio.get('/lits/disponibles');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createHospitalisation(Map<String, dynamic> data) async {
    final response = await _dio.post('/hospitalisations', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> transferHospitalisation(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.post(
      '/consultations/hospitalisations/$id/transfert',
      data: data,
    );
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> facturerHospitalisation(int hospitalisationId) async {
    final response = await _dio.post(
      '/billing/factures/auto-hospitalisation/$hospitalisationId',
    );
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> decalerRdv(int id, String dateHeure) async {
    final response = await _dio.post(
      '/agenda/rendez-vous/$id/decaler',
      data: {'date_heure': dateHeure},
    );
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getExamTypes() async {
    final response = await _dio.get('/laboratory/types');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createExamType(Map<String, dynamic> data) async {
    final response = await _dio.post('/laboratory/types', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> createExamen(Map<String, dynamic> data) async {
    final response = await _dio.post('/laboratory/examens', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> addPrelevement(int examenId) async {
    final response = await _dio.post('/laboratory/examens/$examenId/prelevement');
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getAssurances() async {
    final response = await _dio.get('/billing/assurances');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> createAssurance(Map<String, dynamic> data) async {
    final response = await _dio.post('/billing/assurances', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> createPatientAssurance(Map<String, dynamic> data) async {
    final response = await _dio.post('/billing/patient-assurances', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> createFacture(Map<String, dynamic> data) async {
    final response = await _dio.post('/billing/factures', data: data);
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> addLigneFacture(Map<String, dynamic> data) async {
    final response = await _dio.post('/billing/factures/lignes', data: data);
    return _asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> getCommandesPharmacieAFacturer() async {
    final response = await _dio.get('/pharmacy/commandes-patients/a-facturer');
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> facturerCommandePharmacie(int id) async {
    final response = await _dio.post('/pharmacy/commandes-patients/$id/facturer');
    return _asMap(response.data);
  }

  String getExportPaiementsUrl({int? factureId, String? modePaiement}) {
    final root = activeBaseUrl.endsWith('/')
        ? activeBaseUrl.substring(0, activeBaseUrl.length - 1)
        : activeBaseUrl;
    final params = <String>[];
    if (factureId != null) params.add('facture_id=$factureId');
    if (modePaiement != null && modePaiement.isNotEmpty) {
      params.add('mode_paiement=$modePaiement');
    }
    final qs = params.isEmpty ? '' : '?${params.join('&')}';
    return '$root/billing/paiements/export$qs';
  }

  Future<Map<String, dynamic>> getResultatExamen(int examenId) async {
    final response = await _dio.get('/laboratory/examens/$examenId/resultats');
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> assignSample(int sampleId, {int technicianId = 1}) async {
    final response = await _dio.post(
      '/laborantin/samples/$sampleId/assign',
      data: {'technician_id': technicianId},
    );
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> administrerSoin(int planId) async {
    final response = await _dio.post('/infirmerie/plans-soin/$planId/administrer');
    return _asMap(response.data);
  }
}
