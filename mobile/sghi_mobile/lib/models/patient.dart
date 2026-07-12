import '../utils/parse_id.dart';
class Patient {
  final int id;
  final String nom;
  final String prenom;
  final String telephone;
  final String email;
  final String? qrCode;
  final int version;
  final DateTime createdAt;

  Patient({
    required this.id,
    required this.nom,
    required this.prenom,
    required this.telephone,
    required this.email,
    this.qrCode,
    required this.version,
    required this.createdAt,
  });

  factory Patient.fromJson(Map<String, dynamic> json) {
    return Patient(
      id: parseIdOrThrow(json['id']),
      nom: json['nom'] ?? '',
      prenom: json['prenom'] ?? '',
      telephone: json['telephone'] ?? '',
      email: json['email'] ?? '',
      qrCode: json['qr_code'],
      version: json['version'] ?? 1,
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nom': nom,
    'prenom': prenom,
    'telephone': telephone,
    'email': email,
    'qr_code': qrCode,
    'version': version,
    'created_at': createdAt.toIso8601String(),
  };

  String get fullName => '$nom $prenom';
}