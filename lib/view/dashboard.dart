import 'dart:convert';
import 'dart:io' show Platform; // Add this import
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/view/Jobpost/JobSuccessPage.dart';
import 'package:jithin/view/Jobpost/instant_job_post.dart';
import 'package:jithin/view/Jobpost/job_manage.dart';
import 'package:jithin/view/Jobpost/schedulejob_post.dart';
import 'package:jithin/view/Jobpost/subscription.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> with TickerProviderStateMixin {
  String? _fcmToken;
  String _fcmStatus = '🔄 Sending FCM token...';
  String _token = ""; // Replace with your actual token
  String userName = "Gentleman"; // Default value
  String userImage = "";
  String _activeTab = 'instant';
  late AnimationController _animationController;
  late Animation<double> _flipAnimation;
  late AnimationController _tabAnimationController;
  late Animation<Color?> _tabColorAnimation;
  late Animation<Color?> _textColorAnimation;
  TextEditingController _startTimeController = TextEditingController();
  TextEditingController _endTimeController = TextEditingController();
  TextEditingController _hourlyRateController = TextEditingController();
  TextEditingController _perDeliveryRateController = TextEditingController();
  TextEditingController _jobDetailsController = TextEditingController();
  TextEditingController _jobDateController = TextEditingController();
  List<String> _availableBenefits = ["Free Meals", "Fuel Allowance"];
  List<String> _selectedBenefits = [];
  TextEditingController _customBenefitController = TextEditingController();

  final String _apiUrlBusinesses = ApiConfig.businesses;
  final String _apiUrlJobPosts = ApiConfig.jobposts;
  bool _isLoading = false;
  int? _shopkeeperId;
  String? _authToken;

  // Add this method to get authentication headers
  Map<String, String> _getAuthHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_token',
    };
  }

  bool _isIOS() {
    try {
      // Check if Platform is available (might not be available on web)
      if (kIsWeb) return false; // Web is not iOS

      // For mobile platforms
      return Platform.isIOS;
    } catch (e) {
      // If Platform is not available (web), return false
      return false;
    }
  }

  Future<void> _sendSubscriptionRequest(BuildContext context) async {
    final url = Uri.parse(
      'https://taskova.co.uk/api/ios/subscription-request/',
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString('access_token') ?? '';
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        Navigator.of(context).pop(); // close dialog

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Request sent successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        Navigator.of(context).pop();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send request (${response.statusCode})'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Add this method to check subscription and proceed
  Future<void> _checkSubscriptionAndProceed() async {
    final jobLimits = await _checkInstantJobPostingLimits();
    if (jobLimits == null) return;

    final status = jobLimits['status'];
    final message = jobLimits['message'];
    final limitPlanType = jobLimits['plan_type'];
    final maxDailyPosts = jobLimits['max_daily_posts'] ?? 0;
    final postsToday = jobLimits['posts_today'] ?? 0;

    if (limitPlanType == 'TRIAL') {
      await _publishJobPosting();
      return;
    }

    if (limitPlanType == 'NONE') {
      if (!mounted) return;

      // ANDROID → Navigate to subscription plans page
      if (Platform.isAndroid) {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const SubscriptionPlansPage(),
          ),
        );

        // Optional: handle result if needed
        if (result == true) {
          await _checkSubscriptionAndProceed();
        }

        return;
      }

      // macOS / iOS / others → Show dialog
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            title: const Text('Oops!', style: TextStyle(color: Colors.black87)),
            content: const Text(
              'Your account does not currently have access to this feature. '
              'Please contact the administrator for assistance.',
              style: TextStyle(color: Colors.black87),
            ),
            actions: [
              TextButton(
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF4461F2)),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4461F2),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Send Request'),
                onPressed: () {
                  Navigator.of(context).pop();
                  _sendSubscriptionRequest(context);
                },
              ),
            ],
          );
        },
      );

      return;
    }

    if (limitPlanType == 'BASIC') {
      if (postsToday < maxDailyPosts) {
        await _publishJobPosting();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (limitPlanType == 'PREMIUM') {
      if (postsToday < maxDailyPosts) {
        await _publishJobPosting();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Fallback logic
    int? shopkeeperId = _shopkeeperId;
    if (shopkeeperId == null) {
      shopkeeperId = await _fetchShopkeeperProfileId();
      if (shopkeeperId == null) return;
    }

    final subscription = await _fetchSubscriptionStatus(shopkeeperId);
    if (subscription == null) return;

    final planType = subscription['plan_type'];

    switch (planType) {
      case 'TRIAL':
        await _publishJobPosting();
        break;

      case 'BASIC':
        if (postsToday < maxDailyPosts) {
          await _publishJobPosting();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        break;

      case 'PREMIUM':
        if (postsToday < maxDailyPosts) {
          await _publishJobPosting();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        break;

      default:
        if (!mounted) return;

        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: const Text(
                'Subscription Required',
                style: TextStyle(color: Colors.black87),
              ),
              content: const Text('Please subscribe to post jobs.'),
              actions: [
                TextButton(
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Color(0xFF4461F2)),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4461F2),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('OK'),
                  onPressed: () {
                    // Only close dialog – no navigation
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );

        break;
    }
  }

  Future<bool> _handleIOSSubscription() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('access_token') ?? '';
    print(_token);
    print('90090909090909090');
    try {
      setState(() {
        _isLoading = true;
      });

      final paymentUrl = '${ApiConfig.baseUrl}/api/ios_subscribe/';
      final uri = Uri.parse(paymentUrl);

      // Add token as query parameter if needed
      final finalUri = Uri.parse('$paymentUrl?token=$_token');

      if (await canLaunchUrl(finalUri)) {
        await launchUrl(
          finalUri,
          mode: LaunchMode.externalApplication,
          webOnlyWindowName: '_self',
        );

        setState(() {
          _isLoading = false;
        });

        return true;
      } else {
        setState(() {
          _isLoading = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not open payment page'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return false;
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      print('Error launching payment page: $e');
      return false;
    }
  }

  // Add this method to check job posting limits
  Future<Map<String, dynamic>?> _checkInstantJobPostingLimits() async {
    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/api/job-posts/status/');
      final response = await http.get(url, headers: _getAuthHeaders());

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to check instant job posting limits: ${response.statusCode}',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return null;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error checking instant job posting limits: ${e.toString()}',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }

  // Add this method to publish job posting
  // Add this method to publish job posting
  Future<void> _publishJobPosting() async {
    // Validate required fields for both instant and scheduled jobs
    if (_startTimeController.text.isEmpty || _endTimeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Please select start and end time',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
      return;
    }

    // Validate that at least one rate is provided
    if (_hourlyRateController.text.isEmpty &&
        _perDeliveryRateController.text.isEmpty) {
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text('Please provide either hourly rate or per delivery rate'),
      //     backgroundColor: Colors.red,
      //   ),
      // );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Please provide either hourly rate or per delivery rate',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
      return;
    }

    // Validate job details is not empty
    if (_jobDetailsController.text.isEmpty) {
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text('Please provide job details'),
      //     backgroundColor: Colors.red,
      //   ),
      // );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Please provide job details',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
      return;
    }

    // For scheduled jobs, validate date is not empty
    if (_activeTab == 'scheduled' && _jobDateController.text.isEmpty) {
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text('Please select a job date'),
      //     backgroundColor: Colors.red,
      //   ),
      // );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please select a job date',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: Colors.red.shade600,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          behavior: SnackBarBehavior.floating,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      );
      return;
    }

    // Parse times and validate
    final now = DateTime.now();
    final startTime = _parseTime(_startTimeController.text);
    final endTime = _parseTime(_endTimeController.text);

    if (startTime == null || endTime == null) {
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text('Invalid time format'),
      //     backgroundColor: Colors.red,
      //   ),
      // );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Invalid time format',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
      return;
    }

    // Validate time logic
    if (startTime.isAfter(endTime)) {
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text('Start time must be before end time'),
      //     backgroundColor: Colors.red,
      //   ),
      // );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Start time must be before end time',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
      return;
    }

    if (startTime.isAtSameMomentAs(endTime)) {
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text('Start time and end time must be different'),
      //     backgroundColor: Colors.red,
      //   ),
      // );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Start time and end time must be different',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
      return;
    }

    // For instant jobs, validate against current time
    if (_activeTab == 'instant') {
      print('Now: $now, Start: $startTime, End: $endTime');
      if (endTime.isBefore(now)) {
        // ScaffoldMessenger.of(context).showSnackBar(
        //   SnackBar(
        //     content: Text('End time cannot be in the past'),
        //     backgroundColor: Colors.red,
        //   ),
        // );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error_outline, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'End time cannot be in the past',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'OK',
              textColor: Colors.white,
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
              },
            ),
          ),
        );
        return;
      }

      if (startTime.isBefore(now)) {
        // ScaffoldMessenger.of(context).showSnackBar(
        //   SnackBar(
        //     content: Text('Start time cannot be in the past'),
        //     backgroundColor: Colors.red,
        //   ),
        // );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error_outline, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Start time cannot be in the past',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'OK',
              textColor: Colors.white,
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
              },
            ),
          ),
        );
        return;
      }
    }

    // For scheduled jobs, validate date is not in the past
    if (_activeTab == 'scheduled' && _jobDateController.text.isNotEmpty) {
      final selectedDate = _parseDate(_jobDateController.text);
      if (selectedDate != null) {
        final today = DateTime(now.year, now.month, now.day);
        final jobDate = DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day,
        );

        if (jobDate.isBefore(today)) {
          // ScaffoldMessenger.of(context).showSnackBar(
          //   SnackBar(
          //     content: Text('Job date cannot be in the past'),
          //     backgroundColor: Colors.red,
          //   ),
          // );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Job date cannot be in the past',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.red.shade700,
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'OK',
                textColor: Colors.white,
                onPressed: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                },
              ),
            ),
          );
          return;
        }
      }
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Get business ID first
      final businessId = await _getBusinessId();
      if (businessId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to get business information'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Prepare job posting data
      final jobPostingData = {
        "business": businessId,
        "title": "Delivery Job", // You can customize this
        "description": _jobDetailsController.text,
        "job_date":
            _activeTab == 'instant'
                ? _formatDate(DateTime.now())
                : _parseAndFormatDate(_jobDateController.text),
        "start_time": _formatTimeForAPI(startTime),
        "end_time": _formatTimeForAPI(endTime),
        "hourly_rate":
            _hourlyRateController.text.isNotEmpty
                ? _hourlyRateController.text
                : null,
        "per_delivery_rate":
            _perDeliveryRateController.text.isNotEmpty
                ? _perDeliveryRateController.text
                : null,
        "complimentary_benefits": _selectedBenefits,
        "is_active": true,
        "is_scheduled": _activeTab == 'scheduled',
      };

      final response = await http.post(
        Uri.parse(_apiUrlJobPosts),
        headers: _getAuthHeaders(),
        body: json.encode(jobPostingData),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Clear form
        _startTimeController.clear();
        _endTimeController.clear();
        _hourlyRateController.clear();
        _perDeliveryRateController.clear();
        _jobDetailsController.clear();
        _jobDateController.clear();
        _selectedBenefits.clear();

        // Show success message
        // ScaffoldMessenger.of(context).showSnackBar(
        //   SnackBar(
        //     content: Text('Job posted successfully!'),
        //     backgroundColor: Colors.green,
        //   ),
        // );

        // You can navigate to success page here if needed
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const JobSuccessPage()),
          (Route<dynamic> route) => false,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            // content: Text('Failed to post job: ${response.statusCode} - ${response.body}'),
            content: Text('Limit reached.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          // content: Text('Error: ${e.toString()}'),
          content: Text('Please try again later'),

          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Helper method to parse date from dd/mm/yyyy format
  DateTime? _parseDate(String dateString) {
    try {
      final parts = dateString.split('/');
      if (parts.length != 3) return null;

      final day = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final year = int.parse(parts[2]);

      return DateTime(year, month, day);
    } catch (e) {
      return null;
    }
  }

  // Add these helper methods
  // Add these helper methods
  DateTime? _parseTime(String timeString) {
    try {
      final parts = timeString.split(' ');
      if (parts.length != 2) return null;

      final timePart = parts[0];
      final period = parts[1];

      final timeParts = timePart.split(':');
      if (timeParts.length != 2) return null;

      int hour = int.parse(timeParts[0]);
      final minute = int.parse(timeParts[1]);

      if (period.toUpperCase() == 'PM' && hour != 12) hour += 12;
      if (period.toUpperCase() == 'AM' && hour == 12) hour = 0;

      // Create a DateTime object for today with the parsed time
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day, hour, minute);
    } catch (e) {
      print('Error parsing time: $e');
      return null;
    }
  }

  String _formatTimeForAPI(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _parseAndFormatDate(String dateString) {
    try {
      final parts = dateString.split('/');
      if (parts.length != 3) return _formatDate(DateTime.now());

      final day = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final year = int.parse(parts[2]);

      return '${year}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
    } catch (e) {
      return _formatDate(DateTime.now());
    }
  }

  Future<int?> _getBusinessId() async {
    try {
      final response = await http.get(
        Uri.parse(_apiUrlBusinesses),
        headers: _getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        if (data.isNotEmpty) {
          return data[0]['id']; // Get the first business ID
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _fetchSubscriptionStatus(
    int shopkeeperId,
  ) async {
    try {
      final url = Uri.parse(
        '${ApiConfig.baseUrl}/api/subscription/status/$shopkeeperId/',
      );
      final response = await http.get(url, headers: _getAuthHeaders());

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<int?> _fetchShopkeeperProfileId() async {
    if (_shopkeeperId != null) {
      return _shopkeeperId;
    }

    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/api/shopkeeper/profile/');
      final response = await http.get(url, headers: _getAuthHeaders());

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final profileId = data['personal_profile']?['id'];

        if (mounted && profileId != null) {
          setState(() {
            _shopkeeperId = profileId;
          });
        }

        return profileId;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load profile: ${response.statusCode}'),
            backgroundColor: Colors.red,
          ),
        );
        return null;
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading profile: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    }
  }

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

  Future<void> _fetchUserData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('access_token') ?? '';
    try {
      final response = await http.get(
        Uri.parse(ApiConfig.businesses),
        headers: {'Authorization': 'Bearer $_token'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);

        if (data.isNotEmpty) {
          final business = data[0]; // Get the first business from the list
          setState(() {
            userName = business['name']?.toString() ?? "User";
            userImage = business['image']?.toString() ?? "";
          });
        } else {
          setState(() {
            userName = "User";
            userImage = "";
          });
        }
      } else {
        print("API Error: ${response.statusCode}");
      }
    } catch (e) {
      print("Error fetching user data: $e");
    }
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

  @override
  @override
  void initState() {
    super.initState();
    _initFCM();
    _fetchUserData();

    // Initialize animation controller
    _animationController = AnimationController(
      duration: Duration(milliseconds: 500),
      vsync: this,
    );
    _flipAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    // Tab animation controller
    _tabAnimationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );

    _tabColorAnimation = ColorTween(
      begin: Colors.transparent,
      end: Color(0xFF007AFF),
    ).animate(
      CurvedAnimation(parent: _tabAnimationController, curve: Curves.easeInOut),
    );

    _textColorAnimation = ColorTween(
      begin: Colors.grey[600],
      end: Colors.white,
    ).animate(
      CurvedAnimation(parent: _tabAnimationController, curve: Curves.easeInOut),
    );

    // Set default values
    _jobDetailsController.text = "Need a delivery driver ! ";
    _hourlyRateController.text = "";
    _perDeliveryRateController.text = "";
  }

  @override
  void dispose() {
    _animationController.dispose();
    _startTimeController.dispose();
    _tabAnimationController.dispose();
    _endTimeController.dispose();
    _hourlyRateController.dispose();
    _perDeliveryRateController.dispose();
    _jobDetailsController.dispose();
    _jobDateController.dispose();
    _customBenefitController.dispose(); // Add this line

    super.dispose();
  }

  void _switchTab(String tab) {
    if (_activeTab != tab) {
      // Reset tab animation
      _tabAnimationController.reset();
      // Start both animations
      _tabAnimationController.forward();
      _animationController.forward(from: 0.0);

      // Change content after a small delay
      Future.delayed(Duration(milliseconds: 50), () {
        if (mounted) {
          setState(() {
            _activeTab = tab;
          });
        }
      });
    }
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
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(150),
          child: Container(
            decoration: BoxDecoration(
              color: const Color.fromARGB(255, 255, 255, 255),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(
                  20,
                ), // Adjust curve radius as needed
                bottomRight: Radius.circular(
                  20,
                ), // Adjust curve radius as needed
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  spreadRadius: 2,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: AppBar(
              elevation: 0,
              backgroundColor: Colors.transparent, // Make AppBar transparent
              toolbarHeight: 150,
              title: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo at the top
                  Image.asset(
                    "assets/taskova-logo.png",
                    height: 55,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 8),
                  // User info below the logo
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Welcome Back",
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    userName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      color: Colors.black,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.blue.withOpacity(0.3),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.verified,
                                    color: Colors.blue[700],
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      userImage.isNotEmpty
                          ? CircleAvatar(
                            backgroundImage: NetworkImage(
                              "https://taskova.co.uk$userImage",
                            ),
                            radius: 25,
                          )
                          : const CircleAvatar(
                            backgroundColor: Color.fromARGB(255, 3, 127, 228),
                            radius: 25,
                            child: Icon(
                              Icons.person,
                              size: 22,
                              color: Colors.white,
                            ),
                          ),
                    ],
                  ),

                  SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),

        body: RefreshIndicator(
          onRefresh: () async {
            await Future.delayed(Duration(seconds: 1));
          },
          child: SingleChildScrollView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tabs for Hirefortoday, Schedulejobpost
                _buildJobTypeTabs(),
                SizedBox(height: 20),

                // Animated job form container
                // Animated job form container - Simplified version
                // Animated job form container - Corrected version
                // Animated job form container - FIXED version
                AnimatedBuilder(
                  animation: _flipAnimation,
                  builder: (context, child) {
                    final flipValue = _flipAnimation.value;
                    final isHalfway = flipValue > 0.5;

                    // FIXED: Show the form based on active tab, not animation state
                    Widget currentForm =
                        _activeTab == 'instant'
                            ? _buildInstantJobForm()
                            : _buildScheduledJobForm();

                    return Transform(
                      transform:
                          Matrix4.identity()
                            ..setEntry(3, 2, 0.001)
                            ..rotateY(
                              flipValue * 3.14159,
                            ), // 180 degrees in radians
                      alignment: Alignment.center,
                      child:
                          isHalfway
                              ? Transform(
                                transform:
                                    Matrix4.identity()
                                      ..rotateY(3.14159), // Flip text back
                                alignment: Alignment.center,
                                child: currentForm,
                              )
                              : currentForm,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildJobTypeTabs() {
    return Container(
      height: 45,
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 255, 255, 255),
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildTab(
            label: 'Hire for Today',
            isActive: _activeTab == 'instant',
            onTap: () => _switchTab('instant'),
          ),
          _buildTab(
            label: 'Schedule a Job',
            isActive: _activeTab == 'scheduled',
            onTap: () => _switchTab('scheduled'),
          ),
        ],
      ),
    );
  }

  Widget _buildTab({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: isActive ? Color(0xFF007AFF) : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
            boxShadow:
                isActive
                    ? [
                      BoxShadow(
                        color: Color(0xFF007AFF).withOpacity(0.3),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ]
                    : [],
          ),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: Duration(milliseconds: 300),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : Colors.grey[600],
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInstantJobForm() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "Instant Job",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF002EB5),
                ),
              ),
            ],
          ),
          SizedBox(height: 20),

          // Time Row - Start and End Time side by side
          Row(
            children: [
              Expanded(
                child: _buildTimeField(
                  "Start Time",
                  "08:00 AM",
                  _startTimeController,
                  true,
                ),
              ),
              SizedBox(width: 15),
              Expanded(
                child: _buildTimeField(
                  "End Time",
                  "08:00 PM",
                  _endTimeController,
                  false,
                ),
              ),
            ],
          ),
          SizedBox(height: 15),

          // Hourly Rate
          _buildRateField("Hourly Rate ( £ )", "6", _hourlyRateController),
          SizedBox(height: 15),

          // Per Delivery Rate
          _buildRateField(
            "Per Delivery Rate ( £ )",
            "3",
            _perDeliveryRateController,
          ),
          SizedBox(height: 20),

          // Job Details
          Text(
            "Job Details",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 10),

          _buildJobDetailsField(),
          SizedBox(height: 15),

          // Additional Benefits
          _buildAdditionalBenefits(),
          SizedBox(height: 25),

          // Create Job Button
          _buildCreateJobButton(),
        ],
      ),
    );
  }

  // Helper method to build time field with picker
  Widget _buildTimeField(
    String label,
    String placeholder,
    TextEditingController controller,
    bool isStartTime,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8),
        GestureDetector(
          onTap: () => _selectTime(context, controller, isStartTime),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  controller.text.isEmpty ? placeholder : controller.text,
                  style: TextStyle(
                    fontSize: 15,
                    color:
                        controller.text.isEmpty
                            ? Colors.grey[400]
                            : Colors.black87,
                  ),
                ),
                Icon(Icons.access_time, color: Colors.grey[400], size: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Time picker function
  Future<void> _selectTime(
    BuildContext context,
    TextEditingController controller,
    bool isStartTime,
  ) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: isStartTime ? 8 : 20, minute: 0),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: ThemeData.light().copyWith(
            // Primary color scheme
            primaryColor: Color(0xFF4461F2),
            colorScheme: ColorScheme.light(
              primary: Color(0xFF4461F2),
              onPrimary: Colors.white,
              primaryContainer: Color(0xFFE8ECFF),
              onPrimaryContainer: Color(0xFF001B3D),
              secondary: Color(0xFF5B5E71),
              onSecondary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF1B1B1F),
              surfaceVariant: Color(0xFFE2E1EC),
              onSurfaceVariant: Color(0xFF45464E),
            ),

            // Dialog styling
            dialogTheme: DialogThemeData(
              elevation: 24,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              backgroundColor: Colors.white,
            ),

            // Time picker styling
            timePickerTheme: TimePickerThemeData(
              backgroundColor: Colors.white,

              // Dial styling
              dialBackgroundColor: Color(0xFFF5F6FA),
              dialHandColor: Color(0xFF4461F2),
              dialTextColor: Color(0xFF1B1B1F),

              // Hour/minute selected styling
              hourMinuteColor: Color(0xFFE8ECFF),
              hourMinuteTextColor: Color(0xFF4461F2),

              // Day period (AM/PM) styling
              dayPeriodColor: Color(0xFFE8ECFF),
              dayPeriodTextColor: Color(0xFF4461F2),
              dayPeriodBorderSide: BorderSide(
                color: Color(0xFF4461F2),
                width: 0,
              ),

              // Entry mode (input) styling
              entryModeIconColor: Color(0xFF4461F2),

              // Text styles
              helpTextStyle: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF5B5E71),
                letterSpacing: 0.1,
              ),
              hourMinuteTextStyle: TextStyle(
                fontSize: 57,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.25,
              ),
              dayPeriodTextStyle: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.15,
              ),
              dialTextStyle: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),

              // Shape
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              hourMinuteShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              dayPeriodShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),

            // Text button styling for Cancel/OK
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: Color(0xFF4461F2),
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                textStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),

            // Material 3 settings
            useMaterial3: true,
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        controller.text = _formatTime(picked);
      });
    }
  }

  // Format time to 12-hour format
  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  // Helper method to build rate field
  Widget _buildRateField(
    String label,
    String placeholder,
    TextEditingController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(fontSize: 15, color: Colors.black87),
            decoration: InputDecoration(
              hintText: "£ $placeholder",
              hintStyle: TextStyle(color: Colors.grey[400]),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  // Helper method to build job details field
  Widget _buildJobDetailsField() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: TextField(
        controller: _jobDetailsController,
        maxLines: 4,
        style: TextStyle(fontSize: 15, color: Colors.black87),
        decoration: InputDecoration(
          hintText: "Need a delivery driver ! ",
          hintStyle: TextStyle(color: Colors.grey[400]),
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }

  // Helper method to build additional benefits section
  Widget _buildAdditionalBenefits() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Additional Benefits",
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 10),

        // Selected benefits chips
        if (_selectedBenefits.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                _selectedBenefits.map((benefit) {
                  return _buildBenefitChip(benefit, true);
                }).toList(),
          ),
          SizedBox(height: 10),
        ],

        // Add+ button
        GestureDetector(
          onTap: () {
            _showAddBenefitsPopup();
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Color(0xFF4461F2).withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Add",
                  style: TextStyle(fontSize: 14, color: Color(0xFF4461F2)),
                ),

                Icon(Icons.add, size: 16, color: Color(0xFF4461F2)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Method to show add benefits popup
  void _showAddBenefitsPopup() {
    // Create local copies to manage state within the dialog
    List<String> tempSelectedBenefits = List.from(_selectedBenefits);
    TextEditingController tempCustomController = TextEditingController();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Add Benefits",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, size: 20),
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints(),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),

                    // Available benefits
                    Text(
                      "Available Benefits:",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 8),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          _availableBenefits.map((benefit) {
                            final isSelected = tempSelectedBenefits.contains(
                              benefit,
                            );
                            return GestureDetector(
                              onTap: () {
                                setDialogState(() {
                                  if (isSelected) {
                                    tempSelectedBenefits.remove(benefit);
                                  } else {
                                    // Prevent duplicates
                                    if (!tempSelectedBenefits.contains(
                                      benefit,
                                    )) {
                                      tempSelectedBenefits.add(benefit);
                                    }
                                  }
                                });
                              },
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      isSelected
                                          ? Color(0xFF4461F2).withOpacity(0.2)
                                          : Colors.grey[100],
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color:
                                        isSelected
                                            ? Color(0xFF4461F2)
                                            : Colors.grey[300]!,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isSelected
                                          ? Icons.check_circle
                                          : Icons.radio_button_unchecked,
                                      size: 16,
                                      color:
                                          isSelected
                                              ? Color(0xFF4461F2)
                                              : Colors.grey,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      benefit,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color:
                                            isSelected
                                                ? Color(0xFF4461F2)
                                                : Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                    ),

                    SizedBox(height: 16),

                    // Custom benefit input
                    Text(
                      "Add Custom Benefit:",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 8),

                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: TextField(
                              controller: tempCustomController,
                              decoration: InputDecoration(
                                hintText: "Enter custom benefit...",
                                hintStyle: TextStyle(color: Colors.grey[400]),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            if (tempCustomController.text.trim().isNotEmpty) {
                              final newBenefit =
                                  tempCustomController.text.trim();
                              setDialogState(() {
                                // Prevent duplicates
                                if (!tempSelectedBenefits.contains(
                                  newBenefit,
                                )) {
                                  tempSelectedBenefits.add(newBenefit);
                                }
                                tempCustomController.clear();
                              });
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Color(0xFF4461F2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.add,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 20),

                    // Done button
                    Container(
                      width: double.infinity,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF4461F2), Color(0xFF5B77FF)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            // Update the main state with the selected benefits
                            setState(() {
                              _selectedBenefits = List.from(
                                tempSelectedBenefits,
                              );
                            });
                            Navigator.of(context).pop();
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Center(
                            child: Text(
                              "Done",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Helper method to build benefit chip
  // Helper method to build benefit chip with remove functionality
  Widget _buildBenefitChip(String label, bool isSelected) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Color(0xFF4461F2).withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Color(0xFF4461F2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF4461F2),
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(width: 4),
          GestureDetector(
            onTap: () {
              setState(() {
                _selectedBenefits.remove(label);
              });
            },
            child: Icon(Icons.close, size: 16, color: Color(0xFF4461F2)),
          ),
        ],
      ),
    );
  }

  // Helper method to build create job button
  // Helper method to build create job button
  Widget _buildCreateJobButton() {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF4461F2), Color(0xFF5B77FF)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF4461F2).withOpacity(0.3),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : _checkSubscriptionAndProceed,
          borderRadius: BorderRadius.circular(25),
          child: Center(
            child:
                _isLoading
                    ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                    : Text(
                      "Create Job",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
          ),
        ),
      ),
    );
  }

  Widget _buildScheduledJobForm() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              "Scheduled Job",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF002EB5),
              ),
            ),
          ),
          SizedBox(height: 20),

          // Job Date
          _buildDateField("Job Date", "dd/mm/yyyy", _jobDateController),
          SizedBox(height: 15),

          // Time Row
          Row(
            children: [
              Expanded(
                child: _buildTimeField(
                  "Start Time",
                  "08:00 AM",
                  _startTimeController,
                  true,
                ),
              ),
              SizedBox(width: 15),
              Expanded(
                child: _buildTimeField(
                  "End Time",
                  "06:00 PM",
                  _endTimeController,
                  false,
                ),
              ),
            ],
          ),
          SizedBox(height: 15),

          // Hourly Rate
          _buildRateField("Hourly Rate ( £ )", "6", _hourlyRateController),
          SizedBox(height: 15),

          // Per Delivery Rate
          _buildRateField(
            "Per Delivery Rate ( £ )",
            "3",
            _perDeliveryRateController,
          ),
          SizedBox(height: 20),

          // Job Details
          Text(
            "Job Details",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 10),

          _buildJobDetailsField(),
          SizedBox(height: 15),

          // Additional Benefits
          _buildAdditionalBenefits(),
          SizedBox(height: 25),

          // Create Job Button
          _buildCreateJobButton(),
        ],
      ),
    );
  }

  // Helper method to build date field with picker
  Widget _buildDateField(
    String label,
    String placeholder,
    TextEditingController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8),
        GestureDetector(
          onTap: () => _selectDate(context, controller),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  controller.text.isEmpty ? placeholder : controller.text,
                  style: TextStyle(
                    fontSize: 15,
                    color:
                        controller.text.isEmpty
                            ? Colors.grey[400]
                            : Colors.black87,
                  ),
                ),
                Icon(Icons.calendar_today, color: Colors.grey[400], size: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Date picker function
  Future<void> _selectDate(
    BuildContext context,
    TextEditingController controller,
  ) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 7)),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: Color(0xFF4461F2),
            colorScheme: ColorScheme.light(primary: Color(0xFF4461F2)),
            buttonTheme: ButtonThemeData(textTheme: ButtonTextTheme.primary),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        controller.text =
            "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
      });
    }
  }
}
