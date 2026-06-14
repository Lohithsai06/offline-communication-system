import 'admin_socket_service.dart';
import 'file_manager_service.dart';

class ServiceInitializer {
  static bool initialized = false;

  static Future<void> initAll(AdminSocketService socketService, FileManagerService fileService) async {
    if (initialized) return;

    // 1. Connect socket FIRST
    await socketService.connect();

    // 2. After socket is ready, init file manager with the connected socket
    await fileService.init(socketService);

    initialized = true;
  }
}
