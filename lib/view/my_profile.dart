import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/Model/colors.dart';
import 'package:jithin/auth/logout.dart';
import 'package:jithin/view/busines%20management/business_edit.dart';
import 'package:jithin/view/deleteaccount.dart';
import 'package:jithin/view/edit_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _isLoading = true;
  String _name = 'User';
  String _email = '';
  String _phoneNumber = '';
  String? _accessToken;
  String? _errorMessage;

  // Business information
  List<Map<String, dynamic>> _businesses = [];
  Map<String, dynamic>? _selectedBusiness;

  // Additional user info
  final String _joinDate = 'April 2025';
  String? _profilePicture;

  // Base URL for images
  final String _baseImageUrl = dotenv.env['BASE_URL'] ?? '';

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final prefs = await SharedPreferences.getInstance();
      _accessToken = prefs.getString('access_token');

      if (_accessToken == null) {
        _name = prefs.getString('user_name') ?? 'User';
        _email = prefs.getString('user_email') ?? '';
        _phoneNumber = prefs.getString('user_phone') ?? '';

        setState(() {
          _isLoading = false;
        });
        return;
      }

      try {
        final response = await http
            .get(
              Uri.parse(ApiConfig.shopkeeperProfileUrl),
              headers: {
                'Authorization': 'Bearer $_accessToken',
                'Content-Type': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final personalProfile = data['personal_profile'];

          setState(() {
            _name =
                personalProfile['name'] ??
                prefs.getString('user_name') ??
                'User';
            _email =
                personalProfile['email'] ?? prefs.getString('user_email') ?? '';
            _phoneNumber = personalProfile['phone_number'] ?? '';
            _profilePicture = personalProfile['profile_picture'];
            print('Profile Picture URL: $_profilePicture');

            if (data['businesses'] != null && data['businesses'] is List) {
              _businesses = List<Map<String, dynamic>>.from(data['businesses']);
              if (_businesses.isNotEmpty) {
                _selectedBusiness = _businesses[0];
              }
            }

            _isLoading = false;
          });

          await prefs.setString('user_name', _name);
          await prefs.setString('user_email', _email);
          await prefs.setString('user_phone', _phoneNumber);
        } else if (response.statusCode == 401) {
          final success = await _refreshToken();
          if (success) {
            _loadUserData();
          } else {
            _loadFallbackData(prefs);
          }
        } else {
          _loadFallbackData(prefs);
        }
      } catch (e) {
        _loadFallbackData(prefs);
      }
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      _loadFallbackData(prefs);
    }
  }

  void _loadFallbackData(SharedPreferences prefs) {
    setState(() {
      _name = prefs.getString('user_name') ?? 'User';
      _email = prefs.getString('user_email') ?? '';
      _phoneNumber = prefs.getString('user_phone') ?? '';
      _isLoading = false;
      _errorMessage = 'Could not update profile from server. Using saved data.';
    });
  }

  Future<bool> _refreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');

      if (refreshToken == null) {
        return false;
      }

      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/token/refresh/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh': refreshToken}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _accessToken = data['access'];
        await prefs.setString('access_token', _accessToken!);
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  void _navigateToEditProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => ProfileEditPageClassic(
              initialData: {
                'personal_profile': {
                  'name': _name,
                  'email': _email,
                  'phone_number': _phoneNumber,
                  'profile_picture': _profilePicture,
                },
              },
            ),
      ),
    ).then((updatedData) {
      if (updatedData != null) {
        _loadUserData();
      }
    });
  }

  void _showComingSoonSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.info_outline, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.primaryBlue,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.grey[600],
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSettingsItem(
    IconData icon,
    String title,
    String subtitle, {
    required VoidCallback onTap,
    Color? textColor,
    Color? iconColor,
    bool showArrow = true,
  }) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Icon(
                icon,
                color: iconColor ?? const Color.fromARGB(255, 0, 0, 0),
                size: 24,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textColor ?? const Color.fromARGB(221, 0, 0, 0),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              if (showArrow)
                Icon(Icons.chevron_right, color: Colors.grey[400], size: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      color: const Color.fromARGB(255, 255, 255, 255),
      padding: const EdgeInsets.fromLTRB(20, 60, 20, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey[300]!, width: 2),
                ),
                child: CircleAvatar(
                  radius: 45,
                  backgroundColor: Colors.grey[200],
                  backgroundImage:
                      _profilePicture != null
                          ? CachedNetworkImageProvider(
                            '$_baseImageUrl$_profilePicture',
                          )
                          : null,
                  child:
                      _profilePicture == null
                          ? Icon(
                            Icons.person,
                            size: 45,
                            color: Colors.grey[400],
                          )
                          : null,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: _navigateToEditProfile,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.grey[300]!, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.camera_alt,
                      color: Colors.grey[600],
                      size: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _name,
                        style: GoogleFonts.roboto(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.verified_user,
                        color: const Color.fromARGB(255, 0, 0, 0),
                      ),
                      onPressed: () {},
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                Row(
                  children: [
                    // Icon(
                    //   Icons.workspace_premium,
                    //   size: 14,
                    //   color: Colors.amber[700],
                    // ),
                    // const SizedBox(width: 4),
                    // Text(
                    //   'Premium',
                    //   style: TextStyle(
                    //     fontSize: 13,
                    //     fontWeight: FontWeight.w500,
                    //     color: Colors.amber[700],
                    //   ),
                    // ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Shopkeeper · $_phoneNumber',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
                
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                onRefresh: _loadUserData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProfileHeader(),
                      Container(height: 8, color: Colors.grey[100]),
                      _buildSectionHeader('ACCOUNT SETTINGS'),
                      _buildSettingsItem(
                        Icons.person_outline,
                        'Personal Details',
                        'Update your name, email, and contact number.',
                        onTap: _navigateToEditProfile,
                      ),
                      Divider(height: 1, color: Colors.grey[200]),

                      Divider(height: 1, color: Colors.grey[200]),
                      _buildSettingsItem(
                        Icons.language_outlined,
                        'Language',
                        'Choose your preferred language',
                        onTap: () {
                          _showComingSoonSnackBar(
                            "Language feature is coming soon",
                          );
                        },
                      ),
                      Container(height: 8, color: Colors.grey[100]),
                      _buildSectionHeader('BUSINESS SETTINGS'),
                      _buildSettingsItem(
                        Icons.store_outlined,
                        'Business Details',
                        'Edit your business name, address, logo and other information',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => BusinessEditPageClassic(),
                            ),
                          );
                        },
                      ),

                      Container(height: 8, color: Colors.grey[100]),
                      _buildSectionHeader('SUPPORT'),
                      _buildSettingsItem(
                        Icons.help_outline,
                        'Help & Support',
                        'Get help or contact support',
                        onTap: () {
                          _showComingSoonSnackBar('Support center coming soon');
                        },
                      ),
                      Container(height: 8, color: Colors.grey[100]),
                      // _buildSectionHeader('DANGER ZONE'),
                      _buildSettingsItem(
                        Icons.logout_outlined,
                        'Log Out',
                        'Sign out of your account',
                        textColor: Colors.red[600],
                        iconColor: Colors.red[600],
                        showArrow: false,
                        onTap: () {
                          LogoutService().logout(context);
                        },
                      ),
                      _buildSettingsItem(
                        Icons.delete_outline,
                        'Delete Account',
                        'Permanently delete your account',
                        textColor: Colors.red[600],
                        iconColor: Colors.red[600],
                        showArrow: false,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const DeleteAccountPage(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 32),
                      SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
    );
  }
}
