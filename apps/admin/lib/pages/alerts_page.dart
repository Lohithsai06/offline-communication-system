import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import '../services/admin_socket_service.dart';

class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key});

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  final List<Map<String, dynamic>> _alerts = [];
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = AdminSocketService().alertStream.listen((payload) {
      // play sound and add to list
      SystemSound.play(SystemSoundType.alert);
      setState(() {
        _alerts.insert(0, payload);
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _acknowledge(int index) {
    final alert = _alerts.removeAt(index);
    // optionally emit ack back to server
    AdminSocketService().emitEvent('alert:ack', {'id': alert['id'] ?? alert['deviceId']});
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'System Alerts',
            style: TextStyle(
              color: Color(0xFF9CA3AF),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: _alerts.isEmpty
                ? const Center(child: Text('No alerts', style: TextStyle(color: Color(0xFF9CA3AF))))
                : ListView.builder(
                    itemCount: _alerts.length,
                    itemBuilder: (ctx, i) {
                      final a = _alerts[i];
                      final severity = a['type'] == 'range'
                          ? 'warning'
                          : (a['type'] == 'geofence' ? 'error' : 'info');
                      final title = a['type'] == 'range' ? 'Range Alert' : (a['type'] == 'geofence' ? 'Geofence Alert' : (a['type'] ?? 'Alert'));
                      final message = a['message'] ?? (a['type'] == 'range' ? 'Connectivity or distance exceeded' : a.toString());
                      final time = a['timestamp']?.toString() ?? '';
                      return _AlertCard(
                        icon: severity == 'error' ? Icons.error_rounded : (severity == 'warning' ? Icons.warning_rounded : Icons.info_rounded),
                        title: title,
                        message: message,
                        time: time,
                        severity: severity,
                        trailing: TextButton(onPressed: () => _acknowledge(i), child: const Text('Acknowledge')),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String time;
  final String severity;
  final Widget? trailing;

  const _AlertCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.time,
    required this.severity,
    this.trailing,
  });

  Color get _color {
    switch (severity) {
      case 'error':
        return const Color(0xFFEF4444);
      case 'warning':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF3B82F6);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
          Text(
            time,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
