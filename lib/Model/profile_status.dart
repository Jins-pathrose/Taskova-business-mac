

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/auth/login.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';


/// Model class to parse profile status response
class ProfileStatus {
  final bool isProfileComplete;
  final bool isApproved;
  final String role;
  final bool isEmailVerified;
  final bool isBusinessComplete;

  ProfileStatus({
    required this.isProfileComplete,
    required this.isApproved,
    required this.role,
    required this.isEmailVerified,
    required this.isBusinessComplete,
  });

  factory ProfileStatus.fromJson(Map<String, dynamic> json) {
    return ProfileStatus(
      isProfileComplete: json['is_profile_complete'] ?? false,
      isBusinessComplete: json['is_business_complete'] ?? false,
      isApproved: json['is_approved'] ?? false,
      role: json['role'] ?? "",
      isEmailVerified: json['is_email_verified'] ?? false,
    );
  }

  @override
  String toString() {
    return 'ProfileStatus(isProfileComplete: $isProfileComplete, isApproved: $isApproved, role: $role, isEmailVerified: $isEmailVerified)';
  }
}

/// Refreshes the access token using the refresh token
Future<void> _refreshAccessToken(BuildContext context) async {
  bool _isRefreshing = false; // Local flag to prevent concurrent refreshes
  if (_isRefreshing) return;
  _isRefreshing = true;

  try {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');

    if (refreshToken == null) {
      print('❌ Refresh token not found');
      return;
    }

    final response = await http.post(
      Uri.parse('https://taskova.co.uk/api/token/refresh/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'refresh': refreshToken}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final newAccessToken = data['access'];
      final newRefreshToken = data['refresh'] ?? refreshToken; // Update if backend provides new refresh token

      await prefs.setString('access_token', newAccessToken);
      await prefs.setString('refresh_token', newRefreshToken);
      print('✅ Access token refreshed');
    } else {
      print('❌ Failed to refresh token. Status: ${response.statusCode}');
      print('📦 Response: ${response.body}');
      Navigator.pushAndRemoveUntil(
  context,
  MaterialPageRoute(builder: (context) => const Login()),
  (Route<dynamic> route) => false,
);

    }
  } catch (e) {
    print('🚫 Error refreshing token: $e');
  } finally {
    _isRefreshing = false;
  }
}

/// Fetches the profile status from the API
///
/// Uses the token stored in SharedPreferences
/// @return A Future containing the parsed ProfileStatus object
Future<ProfileStatus?> getProfileStatus(BuildContext context) async {
  try {
    // Get access token from SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    String? accessToken = prefs.getString('access_token');

    if (accessToken == null || accessToken.isEmpty) {
      print('No access token found in SharedPreferences');
      return null;
    }

    // Create the URI for the endpoint
    final uri = Uri.parse(ApiConfig.profileStatusUrl);

    // Set up headers with authorization
    final headers = {
      'Authorization': 'Bearer $accessToken',
    };

    // Create and send the request
    final request = http.Request('GET', uri);
    request.headers.addAll(headers);

    // Send the request and get the response
    final response = await request.send();

    // Check if the request was successful
    if (response.statusCode == 200) {
      // Convert response stream to string
      final responseBody = await response.stream.bytesToString();

      // Parse the JSON response
      final responseData = jsonDecode(responseBody);
      return ProfileStatus.fromJson(responseData);
    } else if (response.statusCode == 401) {
      print('🔄 Token expired, refreshing...');
      await _refreshAccessToken(context);
      final prefs = await SharedPreferences.getInstance();
      accessToken = prefs.getString('access_token');
      if (accessToken != null) {
        final headers = {'Authorization': 'Bearer $accessToken'};
        final retryRequest = http.Request('GET', uri);
        retryRequest.headers.addAll(headers);
        final retryResponse = await retryRequest.send();
        if (retryResponse.statusCode == 200) {
          final retryBody = await retryResponse.stream.bytesToString();
          final retryData = jsonDecode(retryBody);
          return ProfileStatus.fromJson(retryData);
        } else {
          print('❌ Retry failed. Status: ${retryResponse.statusCode}');
          return null;
        }
      } else {
        print('❌ No new access token after refresh');
        return null;
      }
      
    } else {
      logout(context);
      print('Error: ${response.statusCode} - ${response.reasonPhrase}');
      return null;
    }
  } catch (e) {
    print('Request failed: $e');
    return null;
  }
}
 Future<void> logout(BuildContext context) async {
    try {
      // Show loading dialog

      // Get tokens from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final accessToken = prefs.getString('access_token') ?? "";
      final refreshToken = prefs.getString('refresh_token') ?? "";

      // Call logout API
      final response = await http.post(
        Uri.parse(ApiConfig.logoutUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'refresh': refreshToken,
        }),
      );

      // Close the loading dialog

      if (response.statusCode == 200 ||
          response.statusCode == 204 ||
          response.statusCode == 205) {
        // Successfully logged out from server
        Map<String, dynamic> responseData = {};
        try {
          responseData = jsonDecode(response.body);
        } catch (e) {
          // If the response body isn't valid JSON, ignore the error
        }

        String successMessage =
            responseData['message'] ?? "Logged out successfully";
        print("Logged out successfully from server: $successMessage");

        // Show success snackbar

        // Clear stored tokens
        await prefs.remove('access_token');
        await prefs.remove('refresh_token');
        await prefs.remove('user_email');
        await prefs.remove('user_name');

        // Wait a moment to show the snackbar before navigating
        await Future.delayed(Duration(milliseconds: 500));

        // Navigate to login page
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => Login()),
          (Route<dynamic> route) => false,
        );
      } else {
        print("Logout API error: ${response.statusCode} ${response.body}");

        // Show error message
        Map<String, dynamic> errorData = {};
        try {
          errorData = jsonDecode(response.body);
        } catch (e) {
          // If the response body isn't valid JSON, ignore the error
        }


        // We'll still clear tokens and redirect to login page even if the API call fails
        await prefs.remove('access_token');
        await prefs.remove('refresh_token');
        await prefs.remove('user_email');
        await prefs.remove('user_name');

        // Wait a moment to show the snackbar before navigating
        await Future.delayed(Duration(milliseconds: 500));

        // Navigate to login page
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => Login()),
          (Route<dynamic> route) => false,
        );
      }
    } catch (e) {
      // Close the loading dialog if it's showing
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      print("Error during logout: $e");

      // Show error message

      // Try to clear tokens locally anyway
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('access_token');
        await prefs.remove('refresh_token');
        await prefs.remove('user_email');
        await prefs.remove('user_name');

        // Wait a moment to show the snackbar before navigating
        await Future.delayed(Duration(milliseconds: 500));

        // Navigate to login page
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => Login()),
          (Route<dynamic> route) => false,
        );
      } catch (e) {
        print("Error clearing SharedPreferences: $e");
      }
    }
  }
Future<void> checkAndNavigateBasedOnStatus({
  required BuildContext context,
  required Widget profileFillingPage,
  required Widget businessFillingPage,
  required Widget verificationPendingPage,
  required Widget homePage,
}) async {
  try {
    final profileStatus = await getProfileStatus(context);

    if (profileStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to fetch profile status'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!profileStatus.isProfileComplete) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => profileFillingPage),
        (route) => false,
      );
    } else if (!profileStatus.isBusinessComplete) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => businessFillingPage),
        (route) => false,
      );
    } else if (!profileStatus.isApproved) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => verificationPendingPage),
        (route) => false,
      );
    } else {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => homePage),
        (route) => false,
      );
    }
  } catch (e) {
    print('Navigation error: $e');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Error during status check'),
        backgroundColor: Colors.red,
      ),
    );
  }
}