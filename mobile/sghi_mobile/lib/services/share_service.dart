import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';

class ShareService {
  // Partager la localisation d'une salle via WhatsApp
  static Future<void> shareLocationViaWhatsApp({
    required String salleNom,
    required String batiment,
    required String etage,
    String? salleNumero,
  }) async {
    // Obtenir la position actuelle
    Position position = await _getCurrentPosition();
    
    // Créer le message
    String message = '''
📍 *Localisation SGHI*
━━━━━━━━━━━━━━━━━━━━━

🏥 *Service:* $salleNom
🏢 *Bâtiment:* $batiment
📌 *Étage:* $etage
${salleNumero != null ? '🛏️ *Salle:* $salleNumero\n' : ''}

📍 *Coordonnées GPS:*
https://maps.google.com/?q=${position.latitude},${position.longitude}

📱 *Application SGHI*
Système Hospitalier Intégré
    ''';
    
    // Encoder pour WhatsApp
    String encodedMessage = Uri.encodeComponent(message);
    String whatsappUrl = "whatsapp://send?text=$encodedMessage";
    
    try {
      await launchUrl(Uri.parse(whatsappUrl), mode: LaunchMode.externalApplication);
    } catch (e) {
      // Alternative: partage standard
      await SharePlus.instance.share(
        ShareParams(text: message, subject: 'Localisation Salle - SGHI'),
      );
    }
  }

  // Partager la localisation d'un patient (pour visite)
  static Future<void> sharePatientLocation({
    required String patientNom,
    required String lit,
    required String service,
  }) async {
    Position position = await _getCurrentPosition();
    
    String message = '''
👤 *Patient:* $patientNom
🛏️ *Lit:* $lit
🏥 *Service:* $service

📍 *Localisation à l'hôpital:*
https://maps.google.com/?q=${position.latitude},${position.longitude}

📱 *SGHI Medical - Application de suivi patient*
    ''';
    
    String encodedMessage = Uri.encodeComponent(message);
    String whatsappUrl = "whatsapp://send?text=$encodedMessage";
    
    try {
      await launchUrl(Uri.parse(whatsappUrl), mode: LaunchMode.externalApplication);
    } catch (e) {
      await SharePlus.instance.share(
        ShareParams(text: message, subject: 'Visite patient - SGHI'),
      );
    }
  }

  // Partager les résultats d'analyse
  static Future<void> shareLabResults({
    required String patientNom,
    required String examenType,
    required String resultat,
  }) async {
    String message = '''
🔬 *Résultats d'analyse - SGHI*
━━━━━━━━━━━━━━━━━━━━━

👤 *Patient:* $patientNom
🧪 *Examen:* $examenType

📊 *Résultats:*
$resultat

📱 *Application SGHI*
    ''';
    
    await SharePlus.instance.share(
      ShareParams(text: message, subject: 'Résultats laboratoire - $patientNom'),
    );
  }

  // Partager un billet de sortie
  static Future<void> shareDischargeNote({
    required String patientNom,
    required String medecin,
    required String dateSortie,
    required String recommandations,
  }) async {
    String message = '''
🏥 *BILLET DE SORTIE - SGHI*
━━━━━━━━━━━━━━━━━━━━━

👤 *Patient:* $patientNom
👨‍⚕️ *Médecin:* $medecin
📅 *Date de sortie:* $dateSortie

📋 *Recommandations:*
$recommandations

📱 *Merci de votre confiance*
    ''';
    
    await SharePlus.instance.share(
      ShareParams(text: message, subject: 'Billet de sortie - $patientNom'),
    );
  }

  static Future<Position> _getCurrentPosition() async {
    // Vérifier les permissions
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Position(
          latitude: 0,
          longitude: 0,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
      }
    }
    
    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  // Partager simplement un texte
  static Future<void> shareText(String text, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(text: text, subject: subject),
    );
  }
}