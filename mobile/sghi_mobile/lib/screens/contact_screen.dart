import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final _api = ApiService();
  final _formKey = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _sujet = TextEditingController();
  final _message = TextEditingController();

  Map<String, dynamic> _site = {};
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nom.dispose();
    _tel.dispose();
    _email.dispose();
    _sujet.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _site = await _api.getParametresSite();
    } catch (e) {
      debugPrint('ContactScreen: échec chargement paramètres site ($e) — valeurs par défaut utilisées.');
    }
    if (mounted) setState(() => _loading = false);
  }

  String get _adresse =>
      _site['adresse_siege']?.toString() ?? 'Brazzaville, République du Congo';

  String get _telephone => _site['telephone_contact']?.toString() ?? '+242 …';

  String get _emailContact => _site['email_contact']?.toString() ?? '';

  Future<void> _openMaps() async {
    final q = Uri.encodeComponent(_adresse);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$q');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _callPhone() async {
    final tel = _telephone.replaceAll(RegExp(r'\s'), '');
    final uri = Uri.parse('tel:$tel');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _sendEmail() async {
    if (_emailContact.isEmpty) return;
    final uri = Uri.parse('mailto:$_emailContact');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      final res = await _api.sendContactMessage({
        'nom': _nom.text.trim(),
        'telephone': _tel.text.trim(),
        'email': _email.text.trim(),
        'sujet': _sujet.text.trim(),
        'message': _message.text.trim(),
      });
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message envoyé — merci !')),
        );
        _nom.clear();
        _tel.clear();
        _email.clear();
        _sujet.clear();
        _message.clear();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['error']?.toString() ?? 'Échec de l\'envoi')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e')),
        );
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contact'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Nos coordonnées', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.location_on, color: Colors.indigo),
                          title: const Text('Adresse'),
                          subtitle: Text(_adresse),
                          onTap: _openMaps,
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.phone, color: Colors.indigo),
                          title: const Text('Téléphone'),
                          subtitle: Text('$_telephone\nUrgences : 24h/24'),
                          onTap: _callPhone,
                        ),
                        if (_emailContact.isNotEmpty)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.email, color: Colors.indigo),
                            title: const Text('Email'),
                            subtitle: Text(_emailContact),
                            onTap: _sendEmail,
                          ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: _openMaps,
                          icon: const Icon(Icons.map),
                          label: const Text('Ouvrir sur Google Maps'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.pushNamed(context, '/appointments'),
                          icon: const Icon(Icons.calendar_month),
                          label: const Text('Prendre rendez-vous'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Formulaire de contact', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nom,
                            decoration: const InputDecoration(labelText: 'Votre nom *', border: OutlineInputBorder()),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _tel,
                            decoration: const InputDecoration(labelText: 'Téléphone *', border: OutlineInputBorder()),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _email,
                            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _sujet,
                            decoration: const InputDecoration(labelText: 'Sujet *', border: OutlineInputBorder()),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _message,
                            decoration: const InputDecoration(labelText: 'Message *', border: OutlineInputBorder()),
                            maxLines: 4,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _sending ? null : _submit,
                            child: Text(_sending ? 'Envoi…' : 'Envoyer le message'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
