import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../pages/admin_landing_page.dart';

class AdminSettingsPage extends StatefulWidget {
  const AdminSettingsPage({super.key});

  @override
  State<AdminSettingsPage> createState() => _AdminSettingsPageState();
}

class _AdminSettingsPageState extends State<AdminSettingsPage> {
  String? _serverIp;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadServerIp();
  }

  Future<void> _loadServerIp() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _serverIp = prefs.getString('SERVER_IP');
    });
  }

  Future<void> _copyIp() async {
    final display = _serverIp ?? '';
    final text = display.startsWith('http') ? display : 'http://$display';
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('IP Copied!')),
    );
  }

  Future<void> _refreshIp() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getString('SERVER_IP');
      if (current == null || current.isEmpty) {
        throw Exception('No SERVER_IP set');
      }

      final base = current.startsWith('http') ? current : 'http://$current';
      final resp = await http
          .get(Uri.parse('$base/server-info'))
          .timeout(const Duration(seconds: 5));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final newUrl = (data is Map && data['url'] != null) ? data['url'] as String : base;
        await prefs.setString('SERVER_IP', newUrl);
        await _loadServerIp();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('IP refreshed')),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Refresh failed: ${resp.statusCode}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not refresh IP: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _changeIp() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AdminLandingPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sectionHeaderStyle = GoogleFonts.poppins(
      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    );

    final display = _serverIp ?? '';
    final displayUrl = display.isEmpty ? 'Not set' : (display.startsWith('http') ? display : 'http://$display');

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.settings),
            const SizedBox(width: 12),
            Text('Settings', style: GoogleFonts.poppins()),
          ],
        ),
        backgroundColor: theme.appBarTheme.backgroundColor,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Server Information', style: sectionHeaderStyle),
            const SizedBox(height: 12),

            // Server IP Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: theme.brightness == Brightness.dark ? Colors.black26 : Colors.grey.withOpacity(0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Current Server IP', style: GoogleFonts.poppins(textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                  const SizedBox(height: 8),
                  Text(displayUrl, style: GoogleFonts.poppins(textStyle: const TextStyle(fontSize: 14, color: Colors.grey))),
                ],
              ),
            ),

            const SizedBox(height: 20),
            Text('Scan QR Code to Connect', style: sectionHeaderStyle),
            const SizedBox(height: 12),

            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: display.isNotEmpty
                    ? QrImageView(
                        data: display.startsWith('http') ? display : 'http://$display',
                        version: QrVersions.auto,
                        size: 220,
                        errorStateBuilder: (cxt, err) {
                          return const Center(child: Text('Uh oh! QR error'));
                        },
                      )
                    : SizedBox(
                        height: 220,
                        width: 220,
                        child: Center(
                          child: Text('No IP set', style: GoogleFonts.poppins()),
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: display.isNotEmpty ? _copyIp : null,
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text('Copy IP', style: GoogleFonts.poppins()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _refreshIp,
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _isLoading ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text('Refresh IP', style: GoogleFonts.poppins()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _changeIp,
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text('Change IP', style: GoogleFonts.poppins()),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 26),
            const Divider(),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'LAN Offline Communication System v1.0',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
