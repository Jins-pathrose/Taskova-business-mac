import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/Model/colors.dart';
import 'package:jithin/Model/postcode.dart';
import 'package:jithin/language/language_provider.dart';
import 'package:jithin/view/verification.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;



class BusinessFormPage extends StatefulWidget {
  const BusinessFormPage({super.key});

  @override
  State<BusinessFormPage> createState() => _BusinessFormPageState();
}

class _BusinessFormPageState extends State<BusinessFormPage> with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _businessAddressController = TextEditingController();
  final _emailController = TextEditingController();
  final _contactNumberController = TextEditingController();
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();
  final _postcodeController = TextEditingController();

  // Manual address controllers
  final _manualPostcodeController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  final _townController = TextEditingController();

  File? _businessImage;
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;
  String? _accessToken;
  String? _userId;
  final bool _isActive = true;

  // Manual address state
  bool _showManualAddress = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
        WidgetsBinding.instance.addObserver(this); // Add observer
  }
    @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      // App is being closed/killed
      _clearTokenOnAppKill();
    }
  }
   Future<void> _clearTokenOnAppKill() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('access_token');
      await prefs.remove('user_id');
      await prefs.remove('user_email');
      print('Tokens cleared on app kill');
    } catch (e) {
      print('Error clearing tokens on app kill: $e');
    }
  }



  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    print(prefs.getString('access_token'));
    print(prefs.getString('refresh_token'));
    print('00000000000000000000000000000000000000000');
    setState(() {
      _accessToken = prefs.getString('access_token');
      _userId = prefs.getString('user_id');
      final savedEmail = prefs.getString('user_email');
      if (savedEmail != null) {
        _emailController.text = savedEmail;
      }
    });
  }

  void _onAddressSelected(double latitude, double longitude, String address) {
    setState(() {
      _latitudeController.text = latitude.toString();
      _longitudeController.text = longitude.toString();
      _businessAddressController.text = address;
    });
  }

  void _toggleManualAddress() {
    setState(() {
      _showManualAddress = !_showManualAddress;
      if (_showManualAddress) {
        // Clear postcode search data when switching to manual
        _postcodeController.clear();
        _businessAddressController.clear();
        _latitudeController.clear();
        _longitudeController.clear();
      } else {
        // Clear manual address data when switching back to postcode search
        _manualPostcodeController.clear();
        _addressLine1Controller.clear();
        _addressLine2Controller.clear();
        _townController.clear();
      }
    });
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
          _businessImage = compressedImage;
        });
      } else {
        print("Error: Selected image file does not exist at ${image.path}");
        _showSnackbar("Selected image is invalid.", true);
      }
    } else {
      print("No image selected");
    }
  } catch (e) {
    print("Error picking image: $e");
    _showSnackbar("Failed to pick image. Please try again.", true);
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

  void _showSnackbar(String message, bool isError) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
Future<bool> _onWillPop() async {
  final appLanguage = Provider.of<AppLanguage>(context, listen: false);
  
  return await showDialog<bool>(
    context: context,
    barrierDismissible: false, // Prevent dismissing by tapping outside
    builder: (BuildContext context) {
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        title: Row(
          children: [
            Icon(
              Icons.exit_to_app,
              color: Colors.red[600],
              size: 24,
            ),
            const SizedBox(width: 10),
            Text(
              appLanguage.get('Exit App') ?? 'Exit App',
              style: TextStyle(
                color: Colors.red[600],
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          appLanguage.get('Are you sure you want to exit? You will be logged out.') ?? 
          'Are you sure you want to exit? You will be logged out.',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(false); // Don't exit
            },
            child: Text(
              appLanguage.get('cancel') ?? 'Cancel',
              style: const TextStyle(
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              // Remove access token and exit
              await _clearTokenAndExit();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[600],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              appLanguage.get('exit') ?? 'Exit',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      );
    },
  ) ?? false;
}

// Add this method to handle token removal and app exit
Future<void> _clearTokenAndExit() async {
  try {
    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return const Center(
          child: CircularProgressIndicator(
            color: AppColors.primaryBlue,
          ),
        );
      },
    );

    // Clear all stored data
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('user_id');
    await prefs.remove('user_email');
    // Add any other keys you want to clear
    // await prefs.clear(); // Uncomment this if you want to clear all preferences

    // Close loading dialog
    Navigator.of(context).pop();
    
    // Close confirmation dialog
    Navigator.of(context).pop(true);
    
    // Exit the app
    if (Platform.isAndroid) {
      SystemNavigator.pop();  // Exit app on Android
    } else if (Platform.isIOS) {
      // iOS cannot exit → redirect to LoginPage
      exit(0);
    }
  } catch (e) {
    // Close loading dialog if it's showing
    Navigator.of(context).pop();
    
    // Close confirmation dialog
    Navigator.of(context).pop(true);
    
    // Show error message
    _showSnackbar("Error occurred while logging out", true);
    
    // Still exit the app
if (Platform.isAndroid) {
      SystemNavigator.pop();  // Exit app on Android
    } else if (Platform.isIOS) {
      // iOS cannot exit → redirect to LoginPage
      exit(0);
    }  }
}
  Future<bool> _verifyImageFile() async {
    if (_businessImage == null) return true; // Image is optional
    try {
      final exists = await _businessImage!.exists();
      if (!exists) {
        _showSnackbar("Image file doesn't exist", true);
        return false;
      }
      final fileSize = await _businessImage!.length();
      if (fileSize > 5 * 1024 * 1024) {
        _showSnackbar(
          "Image is too large. Please select an image under 5MB.",
          true,
        );
        return false;
      }
      final fileExtension = _businessImage!.path.split('.').last.toLowerCase();
      final validExtensions = ['jpg', 'jpeg', 'png', 'gif'];
      if (!validExtensions.contains(fileExtension)) {
        _showSnackbar("Please select a valid image file (JPG, PNG, GIF)", true);
        return false;
      }
      return true;
    } catch (e) {
      _showSnackbar("Error verifying image file: $e", true);
      return false;
    }
  }
Future<void> _getCoordinatesFromPostcode(String postcode) async {
  if (postcode.isEmpty || !_isValidUKPostcode(postcode)) {
    setState(() {
      _latitudeController.clear();
      _longitudeController.clear();
    });
    return;
  }

  try {
    final response = await http.get(
      Uri.parse(
        'https://api.postcodes.io/postcodes/${postcode.replaceAll(' ', '')}',
      ),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['status'] == 200) {
        final result = data['result'];
        setState(() {
          _latitudeController.text = result['latitude'].toString();
          _longitudeController.text = result['longitude'].toString();
        });
      } else {
        // API returned error for the postcode
        setState(() {
          _latitudeController.clear();
          _longitudeController.clear();
        });
        _showSnackbar("Invalid postcode - please check and try again", true);
      }
    } else {
      setState(() {
        _latitudeController.clear();
        _longitudeController.clear();
      });
    }
  } catch (e) {
    setState(() {
      _latitudeController.clear();
      _longitudeController.clear();
    });
    print('Error getting coordinates: $e');
  }
}
bool _isValidUKPostcode(String postcode) {
  // Basic UK postcode pattern validation
  final pattern = r'^[A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2}$';
  final regExp = RegExp(pattern, caseSensitive: false);
  return regExp.hasMatch(postcode.trim());
}
Future<bool> _validatePostcodeWithAPI(String postcode) async {
  try {
    final response = await http.get(
      Uri.parse(
        'https://api.postcodes.io/postcodes/${postcode.replaceAll(' ', '')}',
      ),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['status'] == 200;
    }
    return false;
  } catch (e) {
    print('Error validating postcode with API: $e');
    return false;
  }
}

  Future<void> _submitBusinessDetails() async {
     if (_formKey.currentState!.validate()) {
    // Add manual postcode validation before proceeding
    if (_showManualAddress) {
      final manualPostcode = _manualPostcodeController.text.trim();
      if (manualPostcode.isNotEmpty && !_isValidUKPostcode(manualPostcode)) {
        _showSnackbar("Please enter a valid UK postcode", true);
        return;
      }
      
      // Also validate if the postcode exists using the API
      if (manualPostcode.isNotEmpty && _isValidUKPostcode(manualPostcode)) {
        final bool isValidPostcode = await _validatePostcodeWithAPI(manualPostcode);
        if (!isValidPostcode) {
          _showSnackbar("The postcode you entered is not valid. Please check and try again.", true);
          return;
        }
      }
    }

    if (_businessImage != null) {
      final imageValid = await _verifyImageFile();
      if (!imageValid) return;
    }

    setState(() {
      _isLoading = true;
    });

      try {
        var headers = {
          'Authorization': 'Bearer $_accessToken',
          'Content-Type': 'multipart/form-data',
        };

        var request = http.MultipartRequest(
          'POST',
          Uri.parse(ApiConfig.regiserBusiness),
        );

        // Prepare address data based on manual or postcode search
        String finalAddress;
        String finalPostcode;

        if (_showManualAddress) {
          // Build address from manual input
          List<String> addressParts = [];
          if (_addressLine1Controller.text.isNotEmpty) {
            addressParts.add(_addressLine1Controller.text);
          }
          if (_addressLine2Controller.text.isNotEmpty) {
            addressParts.add(_addressLine2Controller.text);
          }
          if (_townController.text.isNotEmpty) {
            addressParts.add(_townController.text);
          }
          finalAddress = addressParts.join(', ');
          finalPostcode = _manualPostcodeController.text;
        } else {
          finalAddress = _businessAddressController.text;
          finalPostcode = _postcodeController.text;
        }

        request.fields.addAll({
          'name': _businessNameController.text,
          'address': finalAddress,
          'address_line1':
              _showManualAddress ? _addressLine1Controller.text : '',
          'address_line2':
              _showManualAddress ? _addressLine2Controller.text : '',
          'town': _showManualAddress ? _townController.text : '',
          'email': _emailController.text,
          'contact_number': _contactNumberController.text,
          'latitude':
              _latitudeController.text.isEmpty ? '' : _latitudeController.text,
          'longitude':
              _longitudeController.text.isEmpty
                  ? ''
                  : _longitudeController.text,
          'postcode': finalPostcode,
          'is_active': _isActive.toString(),
          'user': _userId ?? '',
        });

        if (_businessImage != null) {
          request.files.add(
            await http.MultipartFile.fromPath('image', _businessImage!.path),
          );
        }

        request.headers.addAll(headers);
        final appLanguage = Provider.of<AppLanguage>(context, listen: false);

        http.StreamedResponse response = await request.send().timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            throw TimeoutException("Request timed out");
          },
        );

        setState(() {
          _isLoading = false;
        });

        if (response.statusCode == 200 || response.statusCode == 201) {
          _showSnackbar(
            await appLanguage.translate(
              "Business profile created successfully!",
              appLanguage.currentLanguage,
            ),
            false,
          );
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => VerificationPendingPage()),
          );
        } else {
          final errorResponse = await response.stream.bytesToString();
          String errorMessage =
              "Failed to create business profile. Please try again.";
          try {
            final errorData = json.decode(errorResponse);
            errorMessage =
                errorData['error'] ?? errorData['message'] ?? errorMessage;
          } catch (e) {
            // Handle non-JSON response
          }
          _showSnackbar(
            await appLanguage.translate(
              errorMessage,
              appLanguage.currentLanguage,
            ),
            true,
          );
        }
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
        String errorMessage =
            "Connection error. Please check your internet connection.";
        if (e is TimeoutException) {
          errorMessage = "Request timed out. Please try again.";
        }
        final appLanguage = Provider.of<AppLanguage>(context, listen: false);
        _showSnackbar(
          await appLanguage.translate(
            errorMessage,
            appLanguage.currentLanguage,
          ),
          true,
        );
      }
    }
  }
void _handleBackButton() async {
  final shouldExit = await _showExitConfirmationDialog();
  if (shouldExit ?? false) {
    await _clearTokenAndExit();
  }
}

Future<bool?> _showExitConfirmationDialog() async {
  final appLanguage = Provider.of<AppLanguage>(context, listen: false);
  
  return await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        title: Row(
          children: [
            Icon(
              Icons.exit_to_app,
              color: Colors.red[600],
              size: 24,
            ),
            const SizedBox(width: 10),
            Text(
              appLanguage.get('Exit App') ?? 'Exit App',
              style: TextStyle(
                color: Colors.red[600],
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          appLanguage.get('Are you sure you want to exit? You will be logged out.') ?? 
          'Are you sure you want to exit? You will be logged out.',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(false); // Don't exit
            },
            child: Text(
              appLanguage.get('cancel') ?? 'Cancel',
              style: const TextStyle(
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop(true); // Exit
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[600],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              appLanguage.get('exit') ?? 'Exit',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      );
    },
  );
}
  @override
  Widget build(BuildContext context) {
    final appLanguage = Provider.of<AppLanguage>(context);

    return WillPopScope(
      onWillPop: () async {
  final shouldExit = await _showExitConfirmationDialog();
  if (shouldExit ?? false) {
    await _clearTokenAndExit();
    return true;
  }
  return false;
},
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
            automaticallyImplyLeading: true, // This ensures the back button shows
  leading: IconButton(
    icon: const Icon(Icons.arrow_back, color: Colors.white),
    onPressed: () => _handleBackButton(), // Use a separate method
  ),
  title: Text(
    appLanguage.get('Business Details'),
    style: const TextStyle(color: Colors.white),
  ),
  backgroundColor: AppColors.primaryBlue,
  elevation: 0,
  centerTitle: true,
),
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 16.0,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      // Business image picker
                      GestureDetector(
                        onTap: _pickImage,
                        child: Stack(
                          children: [
                            Container(
                              height: 120,
                              width: 120,
                              decoration: BoxDecoration(
                                color: Colors.grey[200],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryBlue,
                                  width: 2,
                                ),
                              ),
                              child:
                                  _businessImage != null
                                      ? ClipOval(
                                        child: Image.file(
                                          _businessImage!,
                                          width: 120,
                                          height: 120,
                                          fit: BoxFit.cover,
                                        ),
                                      )
                                      : Icon(
                                        Icons.business,
                                        size: 60,
                                        color: Colors.grey[400],
                                      ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                height: 36,
                                width: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlue,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  size: 20,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),
                      // Instructions text
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Text(
                          appLanguage.get('business_instructions') ??
                              'Please fill in the details of your business',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[600], fontSize: 14),
                        ),
                      ),
                      const SizedBox(height: 30),
                      // Business Name field
                      TextFormField(
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return appLanguage.get('business_name_required') ??
                                'Business name is required';
                          }
                          return null;
                        },
                        controller: _businessNameController,
                        decoration: InputDecoration(
                          labelText:
                              appLanguage.get('business_name') ?? 'Business Name',
                          hintText:
                              appLanguage.get('enter_business_name') ??
                              'Enter your business name',
                          prefixIcon: const Icon(
                            Icons.business,
                            color: AppColors.secondaryBlue,
                          ),
                          filled: true,
                          fillColor: Colors.grey[50],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.lightBlue,
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primaryBlue,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Email field
                      TextFormField(
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return appLanguage.get('email_required') ??
                                'Email is required';
                          }
                          if (!value.contains('@')) {
                            return appLanguage.get('valid_email_required') ??
                                'Please enter a valid email';
                          }
                          return null;
                        },
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: appLanguage.get('email') ?? 'Email',
                          hintText:
                              appLanguage.get('enter_email') ??
                              'Enter business email',
                          prefixIcon: const Icon(
                            Icons.email_outlined,
                            color: AppColors.secondaryBlue,
                          ),
                          filled: true,
                          fillColor: Colors.grey[50],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.lightBlue,
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primaryBlue,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Contact Number field
                      TextFormField(
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return appLanguage.get('phone_required');
                          }
      
                          final phone = value.replaceAll(
                            RegExp(r'\D'),
                            '',
                          ); // Remove all non-digits
      
                          // Valid UK mobile numbers: start with '07' (local) or '447' (international)
                          final isValidUK =
                              (phone.startsWith('07') && phone.length == 11) ||
                              (phone.startsWith('447') && phone.length == 12);
      
                          if (!isValidUK) {
                            return 'Enter a valid UK mobile number';
                          }
      
                          return null;
                        },
                        controller: _contactNumberController,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: appLanguage.get('phone'),
                          hintText: '07123456789',
                          prefixIcon: Container(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('🇬🇧', style: TextStyle(fontSize: 20)),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.phone_outlined,
                                  color: AppColors.secondaryBlue,
                                ),
                              ],
                            ),
                          ),
                          filled: true,
                          fillColor: Colors.grey[50],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.lightBlue,
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primaryBlue,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
      
                      // Conditional Address Input Section
                      if (!_showManualAddress) ...[
                        // Postcode Search Widget
                        PostcodeSearchWidget(
                          postcodeController: _postcodeController,
                          onAddressSelected: _onAddressSelected,
                          placeholderText:
                              appLanguage.get('postcode') ?? 'Postcode',
                        ),
                        const SizedBox(height: 20),
                        // Business Address field
                        TextFormField(
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return appLanguage.get(
                                    'business_address_required',
                                  ) ??
                                  'Business address is required';
                            }
                            return null;
                          },
                          controller: _businessAddressController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText:
                                appLanguage.get('business_address') ??
                                'Business Address',
                            hintText:
                                appLanguage.get('enter_business_address') ??
                                'Enter your business address',
                            prefixIcon: const Padding(
                              padding: EdgeInsets.only(bottom: 20),
                              child: Icon(
                                Icons.location_on_outlined,
                                color: AppColors.secondaryBlue,
                              ),
                            ),
                            filled: true,
                            fillColor: Colors.grey[50],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.lightBlue,
                                width: 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.primaryBlue,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ],
      
                      // Manual Address Fields
                      if (_showManualAddress) ...[
                        // Manual Postcode field
                        TextFormField(
  validator: (value) {
    if (value == null || value.isEmpty) {
      return 'Postcode is required';
    }
    
    // Validate UK postcode format
    if (!_isValidUKPostcode(value)) {
      return 'Please enter a valid UK postcode';
    }
    
    return null;
  },
  controller: _manualPostcodeController,
  onChanged: (value) {
    // Get coordinates when postcode changes only if it's valid
    if (value.length >= 5 && _isValidUKPostcode(value)) {
      _getCoordinatesFromPostcode(value);
    }
  },
  decoration: InputDecoration(
    labelText: 'Postcode',
    hintText: 'e.g., SW1A 1AA or M1 1AA',
    prefixIcon: const Icon(
      Icons.location_on_outlined,
      color: AppColors.secondaryBlue,
    ),
    filled: true,
    fillColor: Colors.grey[50],
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(
        color: AppColors.lightBlue,
        width: 1,
      ),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(
        color: AppColors.primaryBlue,
        width: 2,
      ),
    ),
  ),
),
                        const SizedBox(height: 20),
                        // Address Line 1 field
                        TextFormField(
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Address Line 1 is required';
                            }
                            return null;
                          },
                          controller: _addressLine1Controller,
                          decoration: InputDecoration(
                            labelText: 'Address Line 1',
                            hintText: 'Enter address line 1',
                            prefixIcon: const Icon(
                              Icons.home_outlined,
                              color: AppColors.secondaryBlue,
                            ),
                            filled: true,
                            fillColor: Colors.grey[50],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.lightBlue,
                                width: 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.primaryBlue,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Address Line 2 field (optional)
                        TextFormField(
                          controller: _addressLine2Controller,
                          decoration: InputDecoration(
                            labelText: 'Address Line 2 (Optional)',
                            hintText: 'Enter address line 2',
                            prefixIcon: const Icon(
                              Icons.home_outlined,
                              color: AppColors.secondaryBlue,
                            ),
                            filled: true,
                            fillColor: Colors.grey[50],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.lightBlue,
                                width: 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.primaryBlue,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Town field
                        TextFormField(
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Town is required';
                            }
                            return null;
                          },
                          controller: _townController,
                          decoration: InputDecoration(
                            labelText: 'Town',
                            hintText: 'Enter town',
                            prefixIcon: const Icon(
                              Icons.location_city_outlined,
                              color: AppColors.secondaryBlue,
                            ),
                            filled: true,
                            fillColor: Colors.grey[50],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.lightBlue,
                                width: 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.primaryBlue,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ],
      
                      const SizedBox(height: 20),
      
                      // Manual Address Toggle Button
                      TextButton.icon(
                        onPressed: _toggleManualAddress,
                        icon: Icon(
                          _showManualAddress ? Icons.search : Icons.edit_location,
                          color: AppColors.primaryBlue,
                        ),
                        label: Text(
                          _showManualAddress
                              ? 'Use Postcode Search'
                              : 'Click here to register address manually',
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
      
                      const SizedBox(height: 20),
      
                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _submitBusinessDetails,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child:
                              _isLoading
                                  ? const CircularProgressIndicator(
                                    color: Colors.white,
                                  )
                                  : Text(
                                    appLanguage.get('save business') ??
                                        'Save Business',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _businessAddressController.dispose();
    _emailController.dispose();
    _contactNumberController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    _postcodeController.dispose();
    _manualPostcodeController.dispose();
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _townController.dispose();
        WidgetsBinding.instance.removeObserver(this); // Remove observer

    super.dispose();
  }
}
