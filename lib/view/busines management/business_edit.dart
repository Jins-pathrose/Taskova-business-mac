

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/Model/postcode.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';


class BusinessEditPageClassic extends StatefulWidget {
  const BusinessEditPageClassic({super.key});

  @override
  State<BusinessEditPageClassic> createState() => _BusinessEditPageClassicState();
}

class _BusinessEditPageClassicState extends State<BusinessEditPageClassic> {
  final _formKey = GlobalKey<FormState>();

  final ImagePicker _picker = ImagePicker();

  TextEditingController _name = TextEditingController();
  TextEditingController _address = TextEditingController();
  TextEditingController _email = TextEditingController();
  TextEditingController _contact = TextEditingController();
  TextEditingController _postcode = TextEditingController();
  TextEditingController _lat = TextEditingController();
  TextEditingController _lng = TextEditingController();
  TextEditingController _manualPostcodeController = TextEditingController();
  TextEditingController _addressLine1Controller = TextEditingController();
  TextEditingController _addressLine2Controller = TextEditingController();
  TextEditingController _townController = TextEditingController();

  String? _token;
  int? _businessId;
  File? _image;
  bool _loading = true;
  String? _error;
  bool _showManualAddress = false;

  static const Color primaryBlue = Color(0xFF1E3A8A);
  static const Color lightBlue = Color(0xFF3B82F6);

  @override
  void initState() {
    super.initState();
    _loadAndFetchFirstBusiness();
  }

  Future<void> _loadAndFetchFirstBusiness() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('access_token');

    if (_token == null) {
      setState(() {
        _error = "Access token missing.";
        _loading = false;
      });
      return;
    }

    final res = await http.get(
      Uri.parse(ApiConfig.businesses),
      headers: {'Authorization': 'Bearer $_token'},
    );

    if (res.statusCode == 200) {
      List businesses = jsonDecode(res.body);
      if (businesses.isEmpty) {
        setState(() {
          _error = "No business found.";
          _loading = false;
        });
        return;
      }

      final first = businesses.first;
      setState(() {
        _businessId = first['id'];
        _name.text = first['name'] ?? '';
        _address.text = first['address'] ?? '';
        _email.text = first['email'] ?? '';
        _contact.text = first['contact_number'] ?? '';
        _postcode.text = first['postcode'] ?? '';
        _lat.text = first['latitude']?.toString() ?? '';
        _lng.text = first['longitude']?.toString() ?? '';
        _addressLine1Controller.text = first['address_line1'] ?? '';
        _addressLine2Controller.text = first['address_line2'] ?? '';
        _townController.text = first['town'] ?? '';
        _manualPostcodeController.text = first['postcode'] ?? '';

        if (first['address_line1'] != null && 
            first['address_line1'].toString().isNotEmpty) {
          _showManualAddress = true;
        }
        _loading = false;
      });
    } else {
      setState(() {
        _error = "Failed to fetch businesses.";
        _loading = false;
      });
    }
  }

  bool _isValidUKPostcode(String postcode) {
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
      return false;
    }
  }

  void _onAddressSelected(double latitude, double longitude, String address) {
    setState(() {
      _lat.text = latitude.toString();
      _lng.text = longitude.toString();
      _address.text = address;
    });

    _showSnackbar('Address updated successfully', false);
  }

  void _toggleManualAddress() {
    setState(() {
      _showManualAddress = !_showManualAddress;
      if (_showManualAddress) {
        _postcode.clear();
        _address.clear();
        _lat.clear();
        _lng.clear();
      } else {
        _manualPostcodeController.clear();
        _addressLine1Controller.clear();
        _addressLine2Controller.clear();
        _townController.clear();
      }
    });
  }

  Future<void> _getCoordinatesFromPostcode(String postcode) async {
    if (postcode.isEmpty || !_isValidUKPostcode(postcode)) {
      setState(() {
        _lat.clear();
        _lng.clear();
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
            _lat.text = result['latitude'].toString();
            _lng.text = result['longitude'].toString();
          });
        } else {
          setState(() {
            _lat.clear();
            _lng.clear();
          });
          _showSnackbar("Invalid postcode - please check and try again", true);
        }
      } else {
        setState(() {
          _lat.clear();
          _lng.clear();
        });
      }
    } catch (e) {
      setState(() {
        _lat.clear();
        _lng.clear();
      });
    }
  }

  void _showSnackbar(String message, bool isError) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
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
          _image = compressedImage;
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

  Future<void> _submit() async {
    if (_businessId == null || !_formKey.currentState!.validate()) return;

    if (_showManualAddress) {
      final manualPostcode = _manualPostcodeController.text.trim();
      if (manualPostcode.isNotEmpty && !_isValidUKPostcode(manualPostcode)) {
        _showSnackbar("Please enter a valid UK postcode format", true);
        return;
      }
      
      if (manualPostcode.isNotEmpty && _isValidUKPostcode(manualPostcode)) {
        final bool isValidPostcode = await _validatePostcodeWithAPI(manualPostcode);
        if (!isValidPostcode) {
          _showSnackbar("The postcode is not valid. Please check and try again.", true);
          return;
        }
      }
    }

    setState(() => _loading = true);

    try {
      final request = http.MultipartRequest(
        'PATCH',
        Uri.parse('${ApiConfig.baseUrl}/api/shopkeeper/businesses/$_businessId/'),
      );

      request.headers['Authorization'] = 'Bearer $_token';

      String finalAddress;
      String finalPostcode;

      if (_showManualAddress) {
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
        finalAddress = _address.text;
        finalPostcode = _postcode.text;
      }

      request.fields.addAll({
        'name': _name.text,
        'address': finalAddress,
        'address_line1': _showManualAddress ? _addressLine1Controller.text : '',
        'address_line2': _showManualAddress ? _addressLine2Controller.text : '',
        'town': _showManualAddress ? _townController.text : '',
        'email': _email.text,
        'contact_number': _contact.text,
        'postcode': finalPostcode,
        'latitude': _lat.text.isEmpty ? '' : _lat.text,
        'longitude': _lng.text.isEmpty ? '' : _lng.text,
      });

      if (_image != null) {
        request.files.add(
          await http.MultipartFile.fromPath('image', _image!.path),
        );
      }

      final response = await request.send();
      final body = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        _showSnackbar("Business updated successfully", false);
        Navigator.pop(context);
      } else {
        _showSnackbar("Error: $body", true);
      }
    } catch (e) {
      _showSnackbar("Connection error: $e", true);
    }

    setState(() => _loading = false);
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    bool readOnly = false,
    int maxLines = 1,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    IconData? prefixIcon,
    Function(String)? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (prefixIcon != null)
            Row(
              children: [
                Icon(prefixIcon, size: 18, color: primaryBlue),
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
            )
          else
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
              filled: true,
              fillColor: readOnly ? Colors.grey[100] : Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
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
                borderSide: const BorderSide(color: primaryBlue, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.red, width: 1.5),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
            ),
            readOnly: readOnly,
            maxLines: maxLines,
            validator: validator,
            keyboardType: keyboardType,
            onChanged: onChanged,
            style: TextStyle(
              fontSize: 14,
              color: readOnly ? Colors.grey[700] : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: Colors.grey[50],
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color.fromARGB(255, 3, 106, 191)),
                strokeWidth: 3,
              ),
              const SizedBox(height: 16),
              Text(
                'Loading business details...',
                style: TextStyle(color: Color.fromARGB(255, 3, 106, 191), fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: Colors.grey[50],
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, color: Colors.red[600], size: 48),
              const SizedBox(height: 16),
              Text(
                _error!,
                style: TextStyle(color: Colors.red[600], fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Edit Business',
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
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Business Details Section
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Business Details',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        _buildTextField(
                          controller: _name,
                          label: 'Business Name',
                          hint: 'Enter business name',
                          prefixIcon: Icons.store,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter business name';
                            }
                            return null;
                          },
                        ),
                        _buildTextField(
                          controller: _email,
                          label: 'Email',
                          hint: 'Business email',
                          prefixIcon: Icons.email,
                          readOnly: true,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        _buildTextField(
                          controller: _contact,
                          label: 'Contact Number',
                          hint: 'Enter contact number',
                          prefixIcon: Icons.phone,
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
                ],
              ),
            ),
            const SizedBox(height: 2),

            // Location Section
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Location Details',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (!_showManualAddress) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue[200]!),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Search by Postcode',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          PostcodeSearchWidget(
                            onAddressSelected: _onAddressSelected,
                            placeholderText: 'Enter postcode',
                            postcodeController: _postcode,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _address,
                      label: 'Address',
                      hint: 'Auto-filled from postcode',
                      prefixIcon: Icons.home,
                      readOnly: true,
                      maxLines: 2,
                    ),
                    _buildTextField(
                      controller: _postcode,
                      label: 'Postcode',
                      hint: 'Selected postcode',
                      prefixIcon: Icons.local_post_office,
                      readOnly: true,
                    ),
                  ],

                  if (_showManualAddress) ...[
                    _buildTextField(
                      controller: _manualPostcodeController,
                      label: 'Postcode',
                      hint: 'Enter postcode',
                      prefixIcon: Icons.location_on,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Postcode is required';
                        }
                        return null;
                      },
                      onChanged: (value) {
                        if (value.length >= 5) {
                          _getCoordinatesFromPostcode(value);
                        }
                      },
                    ),
                    _buildTextField(
                      controller: _addressLine1Controller,
                      label: 'Address Line 1',
                      hint: 'Enter address line 1',
                      prefixIcon: Icons.home,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Address Line 1 is required';
                        }
                        return null;
                      },
                    ),
                    _buildTextField(
                      controller: _addressLine2Controller,
                      label: 'Address Line 2 (Optional)',
                      hint: 'Enter address line 2',
                      prefixIcon: Icons.home,
                    ),
                    _buildTextField(
                      controller: _townController,
                      label: 'Town',
                      hint: 'Enter town',
                      prefixIcon: Icons.location_city,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Town is required';
                        }
                        return null;
                      },
                    ),
                  ],

                  Center(
                    child: TextButton.icon(
                      onPressed: _toggleManualAddress,
                      icon: Icon(
                        _showManualAddress ? Icons.search : Icons.edit_location,
                        color: Color.fromARGB(255, 3, 106, 191),
                      ),
                      label: Text(
                        _showManualAddress
                            ? 'Use Postcode Search'
                            : 'Enter Address Manually',
                        style: const TextStyle(
                          color: Color.fromARGB(255, 3, 106, 191),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),

            // Image Section
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Business Image',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_image != null) ...[
                    Container(
                      width: double.infinity,
                      height: 200,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                        image: DecorationImage(
                          image: FileImage(_image!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _pickImage,
                      icon: Icon(
                        _image == null ? Icons.add_photo_alternate : Icons.change_circle,
                        size: 20,
                      ),
                      label: Text(
                        _image == null ? 'Add Image' : 'Change Image',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: lightBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        elevation: 2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Submit Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color.fromARGB(255, 3, 106, 191),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 2,
                  ),
                  child: _loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Update Business',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _email.dispose();
    _contact.dispose();
    _postcode.dispose();
    _lat.dispose();
    _lng.dispose();
    _manualPostcodeController.dispose();
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _townController.dispose();
    super.dispose();
  }
}