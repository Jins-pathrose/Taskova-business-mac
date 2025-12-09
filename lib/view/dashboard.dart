import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/view/Jobpost/instant_job_post.dart';
import 'package:jithin/view/Jobpost/job_manage.dart';
import 'package:jithin/view/Jobpost/schedulejob_post.dart';
import 'package:shared_preferences/shared_preferences.dart';


class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  String? _fcmToken;
  String _fcmStatus = '🔄 Sending FCM token...';
  Future<bool> _onExit(BuildContext context) async {
    bool shouldExit = await showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(Icons.exit_to_app, color: Colors.orange),
                SizedBox(width: 8),
                Text('Exit Dashboard?'),
              ],
            ),
            content: Text('Are you sure you want to leave this page?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text('Exit'),
              ),
            ],
          ),
    );
    return shouldExit;
  }

  @override
  void initState() {
    super.initState();
    _initFCM();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;

        bool exit = await _onExit(context);
        if (exit) {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            await SystemChannels.platform.invokeMethod('SystemNavigator.pop');
          }
        }
      },
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          elevation: 0,
          backgroundColor: const Color.fromARGB(255, 3, 106, 191),
          centerTitle: true, // keeps the image centered
          title: Image.asset(
            "assets/white-logo.png", // replace with your image path
            height: 55, // adjust height as needed
            fit: BoxFit.contain,
          ),
        ),

        body: RefreshIndicator(
          onRefresh: () async {
            // Add refresh logic here
            await Future.delayed(Duration(seconds: 1));
          },
          child: SingleChildScrollView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Welcome Header
                _buildWelcomeHeader(),
                SizedBox(height: 20),

                // Quick Actions
                _buildQuickActions(context),
                SizedBox(height: 24),

                // Recent Activity Section
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeHeader() {
    return Container(
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF2D3748), // Dark slate gray
            Color(0xFF4A5568), // Medium slate gray
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF2D3748).withOpacity(0.3),
            blurRadius: 15,
            spreadRadius: 0,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Color(0xFF4299E1), // Professional blue accent
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    SizedBox(width: 12),
                    Text(
                      "Welcome back!",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Padding(
                  padding: EdgeInsets.only(left: 16),
                  child: Text(
                    "Manage your delivery jobs and grow your business with our professional platform",
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 15,
                      height: 1.4,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                SizedBox(height: 16),
                Padding(
                  padding: EdgeInsets.only(left: 16),
                  child: Row(children: [
                   
                  ],
                ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _initFCM() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accessToken = prefs.getString('access_token');
      final baseUrl = dotenv.env['BASE_URL'];

      if (accessToken == null) {
        debugPrint('❌ Access token not found');
        setState(() {
          _fcmStatus = '❌ Access token missing';
        });
        return;
      }

      if (baseUrl == null) {
        debugPrint('❌ BASE_URL missing in .env');
        setState(() {
          _fcmStatus = '❌ BASE_URL missing';
        });
        return;
      }

      final token = await FirebaseMessaging.instance.getToken();
      debugPrint('📲 FCM Token: $token');

      if (token != null) {
        setState(() {
          _fcmToken = token;
        });
        await _sendFcmTokenToBackend(token, accessToken, baseUrl);
      } else {
        debugPrint('❌ FCM token is null');
        setState(() {
          _fcmStatus = '❌ Failed to get FCM token';
        });
      }
    } catch (e) {
      debugPrint('🔥 Error initializing FCM: $e');
      setState(() {
        _fcmStatus = '🔥 Error: $e';
      });
    }
  }

  Future<void> _sendFcmTokenToBackend(
    String token,
    String accessToken,
    String baseUrl,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/save-fcm-token/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({'fcm_token': token}),
      );

      if (response.statusCode == 200) {
        debugPrint('✅ FCM token sent to backend.');
        setState(() {
          _fcmStatus = '✅ Token updated successfully.';
        });
      } else {
        debugPrint(
          '❌ Failed to send FCM token. Status: ${response.statusCode}',
        );
        debugPrint('📦 Response: ${response.body}');
        setState(() {
          _fcmStatus = '❌ Failed to update token (${response.statusCode})';
        });
      }
    } catch (e) {
      debugPrint('🚫 Error sending token to backend: $e');
      setState(() {
        _fcmStatus = '🚫 Network error: $e';
      });
    }
  }
}

Widget _buildQuickActions(BuildContext context) {
  return Container(
    padding: EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: const Color.fromARGB(255, 130, 130, 130).withOpacity(0.1),
          spreadRadius: 15,
          blurRadius: 10,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Quick Actions",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D3748),
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 4),
        Container(
          width: 40,
          height: 3,
          decoration: BoxDecoration(
            color: Color(0xFF4299E1),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        SizedBox(height: 24),

        // Vertical alignment of action cards
        _buildActionCard(
          "Hire for Today",
          "Post an instant job and get immediate responses",
          Icons.flash_on,
          Color(0xFF48BB78),
          () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => InstatJobPost()),
            );
          },
        ),
        SizedBox(height: 16),

        _buildActionCard(
          "Schedule Job",
          "Plan and schedule jobs for future dates",
          Icons.schedule,
          Color(0xFFED8936),
          () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ScheduleJobPost()),
            );
          },
        ),
        SizedBox(height: 16),

        _buildActionCard(
          "My Job Posts",
          "View and manage all your job postings",
          Icons.list_alt,
          Color(0xFF4299E1),
          () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => JobManagementPage()),
            );
          },
        ),
      ],
    ),
  );
}

Widget _buildActionCard(
  String title,
  String subtitle,
  IconData icon,
  Color color,
  VoidCallback onTap,
) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey[200]!, width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF718096),
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Color(0xFF9CA3AF), size: 16),
          ],
        ),
      ),
    ),
  );
}
