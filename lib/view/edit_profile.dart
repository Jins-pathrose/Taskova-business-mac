import 'dart:convert';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:jithin/Model/api_config.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';


class ProfileEditPageClassic extends StatefulWidget {
  final Map<String, dynamic>? initialData;

  const ProfileEditPageClassic({super.key, this.initialData});

  @override
  State<ProfileEditPageClassic> createState() => _ProfileEditPageClassicState();
}

class _ProfileEditPageClassicState extends State<ProfileEditPageClassic> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _accessToken;
  File? _selectedImage;
  String? _currentProfilePicture;

  final ImagePicker _picker = ImagePicker();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  final String _baseImageUrl = dotenv.env['BASE_URL'] ?? '';

  @override
  void initState() {
    super.initState();
    _loadAccessToken();
    _initializeData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString('access_token');
  }

  void _initializeData() {
    if (widget.initialData != null) {
      final personalProfile = widget.initialData!['personal_profile'] ?? {};
      _nameController.text = personalProfile['name'] ?? '';
      _emailController.text = personalProfile['email'] ?? '';
      _phoneController.text = personalProfile['phone_number'] ?? '';
      _currentProfilePicture = personalProfile['profile_picture'];
    }
  }

  Future<void> _pickImage() async {
  try {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final File imageFile = File(image.path);
      if (await imageFile.exists()) {
        print("Original image selected: ${image.path}");
        
        // Compress the image
        final compressedImage = await _compressImage(imageFile);
        
        setState(() {
          _selectedImage = compressedImage;
        });
      } else {
        print("Error: Selected image file does not exist at ${image.path}");
      }
    } else {
      print("No image selected");
    }
  } catch (e) {
    print("Error picking image: $e");
  }
}

Future<File> _compressImage(File imageFile) async {
  try {
    // Get the image file size before compression
    final originalSize = await imageFile.length();
    print("Original image size: ${originalSize ~/ 1024} KB");

    // Compress the image
    final compressedBytes = await FlutterImageCompress.compressWithFile(
      imageFile.absolute.path,
      minWidth: 800, // Maximum width
      minHeight: 800, // Maximum height
      quality: 70, // Quality percentage (0-100)
      format: CompressFormat.jpeg, // Output format
    );

    if (compressedBytes != null) {
      // Create a temporary file for the compressed image
      final directory = await getTemporaryDirectory();
      final compressedPath = '${directory.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final compressedFile = File(compressedPath);
      
      // Write compressed bytes to file
      await compressedFile.writeAsBytes(compressedBytes);
      
      // Get the compressed file size
      final compressedSize = await compressedFile.length();
      print("Compressed image size: ${compressedSize ~/ 1024} KB");
      print("Compression ratio: ${(compressedSize / originalSize * 100).toStringAsFixed(1)}%");
      
      return compressedFile;
    } else {
      print("Compression failed, returning original image");
      return imageFile;
    }
  } catch (e) {
    print("Error compressing image: $e");
    // Return original image if compression fails
    return imageFile;
  }
}

  Future<void> _removeImage() async {
    setState(() {
      _selectedImage = null;
      _currentProfilePicture = null;
    });
  }

  Future<bool> _refreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');

      if (refreshToken == null) return false;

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
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (_accessToken == null) {
      print('You need to be logged in to update your profile');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final request = http.MultipartRequest(
        'PATCH',
        Uri.parse('${ApiConfig.baseUrl}/api/shopkeeper/profile/'),
      );

      request.headers.addAll({'Authorization': 'Bearer $_accessToken'});

      request.fields.addAll({
        'personal_profile[name]': _nameController.text.trim(),
        'personal_profile[email]': _emailController.text.trim(),
        'personal_profile[phone_number]': _phoneController.text.trim(),
      });
      print("Updating profile with name: ${_nameController.text.trim()}, email: ${_emailController.text.trim()}, phone: ${_phoneController.text.trim()}, image: ${_selectedImage?.path ?? 'No new image selected'}");
      if (_selectedImage != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'personal_profile[profile_picture]',
            _selectedImage!.path,
          ),
        );
      }

      final response = await request.send().timeout(
        const Duration(seconds: 30),
      );
print("Profile update response status: ${response.statusCode}");
      if (response.statusCode == 200) {
        final responseData = await http.Response.fromStream(response);
        final data = jsonDecode(responseData.body);
        print('Profile updated successfully: $data');

        await _updateLocalStorage(data);
        _showSuccessSnackBar('Profile updated successfully!');
        Navigator.pop(context, data);
      } else if (response.statusCode == 401) {
        final refreshed = await _refreshToken();
        if (refreshed) {
          await _updateProfile();
          return;
        } else {
          print('Session expired. Please login again.');
        }
      } else {
        final responseData = await http.Response.fromStream(response);
        final errorData = jsonDecode(responseData.body);
        print(
          'Failed to update profile: ${errorData['message'] ?? 'Unknown error'}',
        );
      }
    } catch (e) {
      print('Network error: ${e.toString()}');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateLocalStorage(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final personalProfile = data['personal_profile'] ?? {};

    await prefs.setString('user_name', personalProfile['name'] ?? '');
    await prefs.setString('user_email', personalProfile['email'] ?? '');
    await prefs.setString('user_phone', personalProfile['phone_number'] ?? '');
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green[700],
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[700],
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildProfilePictureSection() {
    return Center(
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Color.fromARGB(255, 3, 106, 191),
                    width: 3,
                  ),
                ),
                child: CircleAvatar(
                  radius: 65,
                  backgroundColor: Colors.grey[100],
                  backgroundImage: _selectedImage != null
                      ? FileImage(_selectedImage!)
                      : (_currentProfilePicture != null
                          ? CachedNetworkImageProvider(
                              '$_baseImageUrl$_currentProfilePicture',
                            )
                          : null),
                  child: (_selectedImage == null && _currentProfilePicture == null)
                      ? Icon(
                          Icons.person,
                          size: 70,
                          color: Colors.grey[400],
                        )
                      : null,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Color.fromARGB(255, 3, 106, 191),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'camera') {
                        _pickImage();
                      } else if (value == 'remove') {
                        _removeImage();
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'camera',
                        child: Row(
                          children: [
                            Icon(Icons.camera_alt, size: 20),
                            SizedBox(width: 12),
                            Text('Change Photo'),
                          ],
                        ),
                      ),
                      if (_selectedImage != null || _currentProfilePicture != null)
                        const PopupMenuItem(
                          value: 'remove',
                          child: Row(
                            children: [
                              Icon(Icons.delete, color: Colors.red, size: 20),
                              SizedBox(width: 12),
                              Text(
                                'Remove Photo',
                                style: TextStyle(color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Tap camera icon to change photo',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: Color.fromARGB(255, 3, 106, 191)),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            validator: validator,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: Colors.grey[400]),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey[400]!, width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey[400]!, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color.fromARGB(255, 3, 106, 191),
                  width: 2,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.red, width: 1.5),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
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
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        backgroundColor: Color.fromARGB(255, 3, 106, 191),
        elevation: 2,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color.fromARGB(255, 3, 106, 191),
              ),
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Profile Picture Section
                  Container(
                    width: double.infinity,
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
                    child: _buildProfilePictureSection(),
                  ),
                  const SizedBox(height: 2),

                  // Form Section
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Personal Information',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 20),
                          _buildFormField(
                            controller: _nameController,
                            label: 'Full Name',
                            hint: 'Enter your full name',
                            icon: Icons.person,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Name is required';
                              }
                              if (value.trim().length < 2) {
                                return 'Name must be at least 2 characters';
                              }
                              if (value.trim().length > 30) {
                                return 'Name cannot exceed 30 characters';
                              }
                              return null;
                            },
                          ),
                          _buildFormField(
                            controller: _emailController,
                            label: 'Email Address',
                            hint: 'Enter your email address',
                            icon: Icons.email,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return null;
                              }
                              if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                                  .hasMatch(value)) {
                                return 'Please enter a valid email address';
                              }
                              if (value.trim().length > 30) {
                                return 'Email cannot exceed 30 characters';
                              }
                              return null;
                            },
                          ),
                          _buildFormField(
                            controller: _phoneController,
                            label: 'Phone Number',
                            hint: 'Enter your phone number',
                            icon: Icons.phone,
                            keyboardType: TextInputType.phone,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Number required';
                              }
                              final phone = value.replaceAll(RegExp(r'\D'), '');
                              final isValidUK = (phone.startsWith('07') && phone.length == 11) ||
                                  (phone.startsWith('447') && phone.length == 12);
                              if (!isValidUK) {
                                return 'Enter a valid UK mobile number';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _updateProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color.fromARGB(255, 3, 106, 191),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 2,
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'Save Changes',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton(
                            onPressed: _isLoading ? null : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Color.fromARGB(255, 3, 106, 191),
                              side: BorderSide(
                                color: Color.fromARGB(255, 3, 106, 191),
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }
}