import 'package:flutter/material.dart';
import 'services/admin_socket_service.dart';
import 'pages/dashboard_page.dart';
import 'pages/users_page.dart';
import 'pages/messages_monitor_page.dart';
import 'pages/real_time_map_page.dart';
import 'pages/files_manager_page.dart';
import 'pages/calls_monitor_page.dart';
import 'pages/alerts_page.dart';
import 'pages/admin_settings_page.dart';
import 'widgets/side_nav_bar.dart';
import 'widgets/top_bar.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _selectedIndex = 0;
  final _socketService = AdminSocketService();

  @override
  void initState() {
    super.initState();
    _connectSocket();
  }

  Future<void> _connectSocket() async {
    // AdminSocketService will read SERVER_IP if not provided
    await _socketService.connect();
  }

  @override
  void dispose() {
    _socketService.dispose();
    super.dispose();
  }

  final List<Widget> _pages = const [
    DashboardPage(),
    UsersPage(),
    MessagesMonitorPage(),
    RealTimeMapPage(),
    FilesManagerPage(),
    CallsMonitorPage(),
    AlertsPage(),
    AdminSettingsPage(),
  ];

  final List<String> _pageTitles = const [
    'Dashboard',
    'Users Management',
    'Messages Monitor',
    'Real-Time Map',
    'Files Manager',
    'Calls Monitor',
    'Alerts & Notifications',
    'Admin Settings',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // Side Navigation
          SideNavBar(
            selectedIndex: _selectedIndex,
            onItemSelected: (index) {
              setState(() {
                _selectedIndex = index;
              });
            },
          ),

          // Main Content Area
          Expanded(
            child: Column(
              children: [
                // Top Bar
                TopBar(title: _pageTitles[_selectedIndex]),

                // Page Content
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _pages[_selectedIndex],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
