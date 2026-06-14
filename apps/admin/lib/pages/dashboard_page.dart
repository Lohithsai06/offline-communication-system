import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String? _serverIp;
  int totalUsers = 0;
  int activeUsers = 0;
  int messagesToday = 0;
  int filesShared = 0;
  List<dynamic> recentActivity = [];
  bool isLoading = true;
  String? errorMessage;
  io.Socket? _socket;
  StreamSubscription? _statsSubscription;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('SERVER_IP') ?? '10.0.2.2:5000';
    
    setState(() {
      _serverIp = ip;
    });

    await _fetchStats();
    await _setupSocket(ip);
  }

  Future<void> _fetchStats() async {
    if (_serverIp == null || _serverIp!.isEmpty) return;
    
    try {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });

      // Build URL properly - avoid double http://
      String serverUrl = _serverIp!.replaceAll('http://', '').replaceAll('https://', '');
      if (serverUrl.endsWith('/')) {
        serverUrl = serverUrl.substring(0, serverUrl.length - 1);
      }
      final url = 'http://$serverUrl/stats/overview';
      debugPrint('Fetching stats from: $url');

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint('Stats response: $data');
        
        if (mounted) {
          setState(() {
            totalUsers = data['totalUsers'] ?? 0;
            activeUsers = data['activeUsers'] ?? data['activeNow'] ?? 0;
            messagesToday = data['messagesToday'] ?? 0;
            filesShared = data['filesShared'] ?? 0;
            recentActivity = data['recentActivity'] ?? [];
            isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            errorMessage = 'Server returned ${response.statusCode}';
            isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          errorMessage = 'Failed to fetch stats: $e';
          isLoading = false;
        });
      }
      debugPrint('Error fetching stats: $e');
    }
  }

  Future<void> _setupSocket(String ip) async {
    String cleanIp = ip.replaceAll('http://', '').replaceAll('https://', '');
    if (cleanIp.endsWith('/')) {
      cleanIp = cleanIp.substring(0, cleanIp.length - 1);
    }
    final baseUrl = 'http://$cleanIp';
    
    try {
      _socket = io.io(baseUrl, io.OptionBuilder().setTransports(['websocket']).build());

      _socket?.onConnect((_) {
        debugPrint('Admin dashboard connected to socket');
        _socket?.emit('admin:join-room');
      });

      _socket?.on('admin:stats', (data) {
        if (mounted) {
          setState(() {
            totalUsers = data['totalUsers'] ?? 0;
            activeUsers = data['activeUsers'] ?? 0;
            messagesToday = data['messagesToday'] ?? 0;
            filesShared = data['filesShared'] ?? 0;
          });
        }
      });

      _socket?.on('messages:new', (data) {
        // Refresh stats when new message arrives
        _fetchStats();
      });

      _socket?.on('files:new', (data) {
        // Refresh stats when new file is shared
        _fetchStats();
      });

      _socket?.onDisconnect((_) {
        debugPrint('Admin dashboard disconnected');
      });

      _socket?.onError((error) {
        debugPrint('Socket error: $error');
      });
    } catch (e) {
      debugPrint('Socket setup error: $e');
    }
  }

  @override
  void dispose() {
    _socket?.disconnect();
    _statsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<String?>(
            future: _getServerIp(),
            builder: (context, snap) {
              final ip = snap.data ?? 'Not connected';
              final display = ip.startsWith('http') ? ip : 'http://$ip';
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Connected to server: $display',
                      style: const TextStyle(
                        color: Color(0xFF9CA3AF),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _fetchStats,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
              );
            },
          ),
          if (errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade900.withOpacity(0.3),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade700),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error, color: Colors.red),
                  const SizedBox(width: 12),
                  Expanded(child: Text(errorMessage!, style: const TextStyle(color: Colors.red))),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const Text(
            'System Overview',
            style: TextStyle(
              color: Color(0xFF9CA3AF),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 24),

          // Stats Cards with loading
          if (isLoading)
            Row(
              children: [
                Expanded(child: _buildSkeletonCard()),
                const SizedBox(width: 16),
                Expanded(child: _buildSkeletonCard()),
                const SizedBox(width: 16),
                Expanded(child: _buildSkeletonCard()),
                const SizedBox(width: 16),
                Expanded(child: _buildSkeletonCard()),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Total Users',
                    value: totalUsers.toString(),
                    icon: Icons.people_rounded,
                    color: const Color(0xFF6366F1),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _StatCard(
                    title: 'Active Now',
                    value: activeUsers.toString(),
                    icon: Icons.circle,
                    color: const Color(0xFF10B981),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _StatCard(
                    title: 'Messages Today',
                    value: messagesToday.toString(),
                    icon: Icons.message_rounded,
                    color: const Color(0xFF8B5CF6),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _StatCard(
                    title: 'Files Shared',
                    value: filesShared.toString(),
                    icon: Icons.folder_rounded,
                    color: const Color(0xFFF59E0B),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 32),

          // Activity Section
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: _ActivityCard(recentActivity: recentActivity),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _QuickActionsCard(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.grey.shade700,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: 60,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.grey.shade700,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF9CA3AF),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final List<dynamic> recentActivity;

  const _ActivityCard({required this.recentActivity});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Activity',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          if (recentActivity.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.analytics_rounded,
                    size: 64,
                    color: Colors.white.withOpacity(0.1),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No activity yet',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.3),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recentActivity.length,
              separatorBuilder: (_, __) => Divider(color: Colors.grey.shade700),
              itemBuilder: (context, index) {
                final activity = recentActivity[index];
                final fromUsername = activity['fromUsername'] ?? 'Unknown';
                final toUsername = activity['toUsername'] ?? 'Unknown';
                final displayType = activity['displayType'] ?? 'Message';
                final timestamp = activity['timestamp'] != null
                    ? DateTime.parse(activity['timestamp']).toString().substring(0, 16)
                    : 'N/A';

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$displayType: $fromUsername → $toUsername',
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              timestamp,
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _QuickActionsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick Actions',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          _QuickActionButton(
            icon: Icons.person_add_rounded,
            label: 'Add User',
            color: const Color(0xFF6366F1),
          ),
          const SizedBox(height: 12),
          _QuickActionButton(
            icon: Icons.broadcast_on_home_rounded,
            label: 'Send Broadcast',
            color: const Color(0xFF8B5CF6),
          ),
          const SizedBox(height: 12),
          _QuickActionButton(
            icon: Icons.download_rounded,
            label: 'Export Data',
            color: const Color(0xFF10B981),
          ),
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {},
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<String?> _getServerIp() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('SERVER_IP');
}
