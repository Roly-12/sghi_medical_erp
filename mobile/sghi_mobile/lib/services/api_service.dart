import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';
import 'auth_service.dart';
import 'storage_service.dart';

class ApiService {
  static String get baseUrl => ApiConfig.baseUrl;

  late final Dio _dio;
  String? _resolvedBase;
  final _storage = const FlutterSecureStorage();
  final _storageService = StorageService();

  List<String> get _baseUrlCandidates {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) return [ApiConfig.baseUrl];
    return [
      ApiConfig.baseUrl,
      'http://${ApiConfig.lanHost}:8000/api/v1',
      'http://10.0.2.2:8000/api/v1',
      'http://127.0.0.1:8000/api/v1',
    ];
  }

  void _pinResolvedBase(String root) {
    if (_resolvedBase != null) return;
    _resolvedBase = root;
    _dio.options.baseUrl = root;
    debugPrint('[SGHI] API active : $root');
  }

  Future<void> _resolveWorkingBase() async {
    if (_resolvedBase != null) return;
    for (final root in _baseUrlCandidates) {
      _dio.options.baseUrl = root;
      try {
        final response = await _dio.get('/health');
        final data = response.data;
        final ok = data is Map
            ? (data['status'] == 'ok' || data['database'] == 'online')
            : response.statusCode == 200;
        if (ok) {
          _pinResolvedBase(root);
          return;
        }
      } catch (e) {
        debugPrint('[SGHI] health $root: $e');
      }
    }
    _dio.options.baseUrl = baseUrl;
  }

  /// Après un POST réussi (login/MFA), garde la même base que la connexion.
  void _pinBaseFromLastRequest() {
    _pinResolvedBase(_dio.options.baseUrl);
  }

  ApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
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

  Map<String, dynamic> _dioErrorMap(DioException e) {
    final data = e.response?.data;
    if (data is Map) return data as Map<String, dynamic>;
    if (data is String && data.isNotEmpty) {
      return {'success': false, 'error': data};
    }
    return {
      'success': false,
      'error': e.message ?? 'Connexion impossible (${ApiConfig.baseUrl})',
    };
  }

  List<Map<String, dynamic>> _unwrapList(dynamic data) {
    if (data is List) {
      return data.cast<Map<String, dynamic>>();
    }
    if (data is Map && data['items'] is List) {
      return (data['items'] as List).cast<Map<String, dynamic>>();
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

  String get activeBaseUrl => _resolvedBase ?? baseUrl;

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
      final code = lastError.response?.statusCode;
      throw Exception(
        'Connexion API impossible (${code ?? 'réseau'}).\n${ApiConfig.helpMessage}',
      );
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
  }) async {
    final response = await _dio.post(
      '/billing/paiements',
      data: {
        'facture_id': factureId,
        'mode_paiement': method,
        'montant': amount,
        'reference': phoneNumber,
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

  Future<List<Map<String, dynamic>>> getConsultations() async {
    final response = await _dio.get('/consultations/consultations');
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> getPrescriptionsStaff() async {
    final response = await _dio.get('/clinical/prescriptions');
    if (response.data is List) {
      return (response.data as List).cast<Map<String, dynamic>>();
    }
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

  Future<Map<String, dynamic>> getParametresSite() async {
    await _resolveWorkingBase();
    try {
      final response = await _dio.get('/parametres');
      return _asMap(response.data);
    } on DioException catch (e) {
      return _dioErrorMap(e);
    }
  }

  Future<List<Map<String, dynamic>>> getPharmacyProducts() async {
    final response = await _dio.get('/pharmacy/produits');
    return _unwrapList(response.data);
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
      '/prescriptions',
      queryParameters: queryParameters,
    );
    return _unwrapList(response.data);
  }

  Future<Map<String, dynamic>> validatePrescription(int prescriptionId) async {
    final response = await _dio.post('/prescriptions/$prescriptionId/valider');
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

  Future<List<Map<String, dynamic>>> getMesSuiviPostOp() async {
    final response = await _dio.get('/mobile/mes/suivi-post-op');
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
    return response.data as Map<String, dynamic>;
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
}
