# Dépendances mobile SGHI

## Stack principale
- Flutter SDK 3.10+
- Dart SDK compatible
- Package HTTP / Dio pour les appels réseau
- Secure storage pour les tokens
- Connectivity, notifications, QR, geolocation, webview

## Dépendances principales
Le fichier principal est [mobile/sghi_mobile/pubspec.yaml](../mobile/sghi_mobile/pubspec.yaml).

### Installation
```bash
cd mobile/sghi_mobile
flutter pub get
```

### Configuration API
Le point central est [mobile/sghi_mobile/lib/config/api_config.dart](../mobile/sghi_mobile/lib/config/api_config.dart).

- Développement local : utiliser l’URL locale du backend
- Émulateur Android : utiliser http://10.0.2.2:8000/api/v1
- App physique / production : injecter l’URL distante via --dart-define=API_BASE_URL=...

### Exemples
```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
flutter build apk --dart-define=API_BASE_URL=https://api.sghi-medical.com/api/v1
```
