import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'pages/admin_landing_page.dart';
import 'admin_shell.dart';
import 'services/admin_socket_service.dart';
import 'services/file_manager_service.dart';
import 'services/service_initializer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize socket and file manager before runApp to ensure streams exist
  final socketService = AdminSocketService();
  final fileManagerService = FileManagerService();

  await ServiceInitializer.initAll(socketService, fileManagerService);

  runApp(
    MultiProvider(
      providers: [
        Provider<AdminSocketService>.value(value: socketService),
        Provider<FileManagerService>.value(value: fileManagerService),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Future<String?> _getSavedServer() async {
    final prefs = await SharedPreferences.getInstance();
    // Support migration from old 'server_url' key if present
    final legacy = prefs.getString('server_url');
    final current = prefs.getString('SERVER_IP');
    if ((current == null || current.isEmpty) && legacy != null && legacy.isNotEmpty) {
      await prefs.setString('SERVER_IP', legacy);
      return legacy;
    }
    return current;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: FutureBuilder<String?>(
        future: _getSavedServer(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              backgroundColor: Color(0xFF111827),
              body: Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF6366F1),
                ),
              ),
            );
          }

          final server = snapshot.data;
          if (server == null || server.isEmpty) {
            return const AdminLandingPage();
          } else {
            return const AdminDashboard();
          }
        },
      ),
    );
  }
}
