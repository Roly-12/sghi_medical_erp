import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/patient_provider.dart';

class PatientListScreen extends StatefulWidget {
  const PatientListScreen({super.key});

  @override
  State<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends State<PatientListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<PatientProvider>(context, listen: false).fetchPatients();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SGHI - Patients'),
        actions: [
          Consumer<PatientProvider>(
            builder: (ctx, provider, _) {
              return Icon(
                provider.isOffline ? Icons.offline_bolt : Icons.wifi,
                color: provider.isOffline ? Colors.orange : Colors.green,
              );
            },
          ),
        ],
      ),
      body: Consumer<PatientProvider>(
        builder: (ctx, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.patients.isEmpty) {
            return const Center(child: Text('Aucun patient'));
          }
          return ListView.builder(
            itemCount: provider.patients.length,
            itemBuilder: (ctx, index) {
              final patient = provider.patients[index];
              final nom = patient['nom']?.toString() ?? '?';
              return ListTile(
                leading: CircleAvatar(child: Text(nom.isNotEmpty ? nom[0] : '?')),
                title: Text('${patient['nom'] ?? ''} ${patient['prenom'] ?? ''}'),
                subtitle: Text(patient['telephone']?.toString() ?? 'Pas de téléphone'),
              );
            },
          );
        },
      ),
    );
  }
}
