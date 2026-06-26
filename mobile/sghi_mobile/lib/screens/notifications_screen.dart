import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _apiService = ApiService();
  
  List<dynamic> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    try {
      final notifications = await _apiService.getNotifications();
      setState(() {
        _notifications = notifications;
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  Future<void> _markAsRead(dynamic notification) async {
    // TODO: Implement mark as read
    setState(() {
      notification['read'] = true;
    });
  }

  Future<void> _markAllAsRead() async {
    // TODO: Implement mark all as read
    setState(() {
      for (var notif in _notifications) {
        notif['read'] = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications.where((n) => n['read'] != true).length;
    
    return AppScaffold(
      title: 'Notifications',
      variant: 'staff',
      actions: [
        if (unreadCount > 0)
          TextButton.icon(
            onPressed: _markAllAsRead,
            icon: const Icon(Icons.mark_email_read),
            label: const Text('Tout lire'),
          ),
      ],
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? const Center(child: Text('Aucune notification'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notif = _notifications[index];
                    return _notificationCard(notif);
                  },
                ),
    );
  }

  Widget _notificationCard(dynamic notif) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        color: notif['read'] != true ? Colors.blue.shade50 : null,
        child: ListTile(
          leading: Icon(
            _getNotificationIcon(notif['type']),
            color: notif['read'] != true ? Colors.blue : Colors.grey,
          ),
          title: Text(
            notif['title'] ?? 'Notification',
            style: TextStyle(
              fontWeight: notif['read'] != true ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notif['message'] ?? ''),
              const SizedBox(height: 4),
              Text(
                notif['created_at'] ?? '',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          trailing: notif['read'] != true
              ? Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(5),
                  ),
                )
              : null,
          onTap: () {
            _markAsRead(notif);
            // TODO: Navigate to related screen
          },
        ),
      );

  IconData _getNotificationIcon(String? type) {
    switch (type) {
      case 'CONSULTATION':
        return Icons.medical_services;
      case 'ORDONNANCE':
        return Icons.medication;
      case 'PAIEMENT':
        return Icons.payment;
      case 'RENDEZ_VOUS':
        return Icons.calendar_today;
      case 'HOSPITALISATION':
        return Icons.local_hospital;
      case 'MESSAGE':
        return Icons.message;
      default:
        return Icons.notifications;
    }
  }
}
