import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/Model/colors.dart';
import 'package:jithin/view/Jobpost/JobSuccessPage.dart';
import 'package:jithin/view/Jobpost/subscription.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;


class InstatJobPost extends StatefulWidget {
  const InstatJobPost({super.key});

  @override
  _InstatJobPostState createState() => _InstatJobPostState();
}

class _InstatJobPostState extends State<InstatJobPost> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isLoadingBusinesses = true;
  List<dynamic> _businesses = [];
  int? _selectedBusinessId;
  String? _authToken;
  int? _shopkeeperId;

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _hourlyRateController = TextEditingController();
  final _perDeliveryRateController = TextEditingController();
  final _otherBenefitController = TextEditingController();
bool _showOtherBenefitField = false;

  // Complimentary benefits
  final List<String> _availableBenefits = [
    'Free Meals',
    'Fuel Allowance',
    'Other', 

  ];

  List<String> _selectedBenefits = [];

  // Description options
  final List<String> _descriptionOptions = [
    'Looking for reliable delivery personnel',
    'Need experienced kitchen staff',
    'Seeking friendly customer service representatives',
    'Hiring part-time cashiers',
    'Need skilled baristas',
    'Looking for warehouse workers',
    'Seeking cleaning staff',
    'Need retail sales associates',
    'Hiring food preparation staff',
    'Looking for security personnel',
    'Need maintenance workers',
    'Seeking administrative assistants',
  ];

  // Default to today for instant job posting
  DateTime _postDate = DateTime.now();
  DateTime _startTime = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
    9,
    0,
  );
  DateTime _endTime = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
    17,
    0,
  );

  bool _showHourlyRate = true;
  bool _showPerDeliveryRate = true;

  final String _apiUrlBusinesses = ApiConfig.businesses;
  final String _apiUrlJobPosts = ApiConfig.jobposts;

  @override

  void initState() {
    super.initState();
    _loadToken().then((_) {
      _fetchBusinesses();
      _fetchAndStoreShopkeeperId();
    });
  }

  @override
  void dispose() {
      _otherBenefitController.dispose(); // Add this line

    super.dispose();
  }

  Future<void> _loadToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _authToken = prefs.getString('access_token');
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load token: ${e.toString()}')),
        );
      }
    }
  }

  Map<String, String> _getAuthHeaders() {
    return {
      'Authorization': 'Bearer $_authToken',
      'Content-Type': 'application/json',
    };
  }

  Future<void> _fetchBusinesses() async {
    if (_authToken == null) {
      if (mounted) {
        setState(() {
          _isLoadingBusinesses = false;
        });
      }
      return;
    }

    try {
      final response = await http.get(
        Uri.parse(_apiUrlBusinesses),
        headers: _getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _businesses = data;
            if (_businesses.isNotEmpty) {
              _selectedBusinessId = _businesses[0]['id'];
            }
          });
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to fetch businesses: ${response.statusCode}',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error fetching businesses: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingBusinesses = false;
        });
      }
    }
  }

  Future<void> _selectTime(BuildContext context, bool isStartTime) async {
    TimeOfDay initialTime =
        isStartTime ? TimeOfDay.fromDateTime(_startTime) : TimeOfDay.fromDateTime(_endTime);

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.primaryBlue,
              secondary: AppColors.secondaryBlue,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        if (isStartTime) {
          _startTime = DateTime(
            _postDate.year,
            _postDate.month,
            _postDate.day,
            picked.hour,
            picked.minute,
          );
        } else {
          _endTime = DateTime(
            _postDate.year,
            _postDate.month,
            _postDate.day,
            picked.hour,
            picked.minute,
          );
        }
      });
    }
  }

  void _showDescriptionOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.lightGray,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.description, color: AppColors.primaryBlue),
                  const SizedBox(width: 8),
                  Text(
                    'Select Description',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: _descriptionOptions.length,
                  itemBuilder: (context, index) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(_descriptionOptions[index]),
                        onTap: () {
                          _descriptionController.text = _descriptionOptions[index];
                          Navigator.pop(context);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showBenefitsSelection() {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Text(
                  'Benefits',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 20),
                
                // Benefits List
                Column(
                  children: [
                    ..._availableBenefits.map((benefit) {
                      final isSelected = _selectedBenefits.contains(benefit) || 
                                       (benefit == 'Other' && _showOtherBenefitField);
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          onTap: () {
                            setModalState(() {
                              if (benefit == 'Other') {
                                _showOtherBenefitField = !_showOtherBenefitField;
                                if (!_showOtherBenefitField) {
                                  _otherBenefitController.clear();
                                }
                              } else {
                                if (isSelected) {
                                  _selectedBenefits.remove(benefit);
                                } else {
                                  _selectedBenefits.add(benefit);
                                }
                              }
                            });
                            setState(() {});
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primaryBlue.withOpacity(0.1) : Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? AppColors.primaryBlue : Colors.grey[300]!,
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isSelected ? AppColors.primaryBlue : Colors.transparent,
                                    border: Border.all(
                                      color: isSelected ? AppColors.primaryBlue : Colors.grey[400]!,
                                      width: 2,
                                    ),
                                  ),
                                  child: isSelected
                                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                                      : null,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  benefit,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: isSelected ? AppColors.primaryBlue : AppColors.darkText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                    
                    // Other benefit input
                    if (_showOtherBenefitField) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Custom Benefit',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.darkText,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _otherBenefitController,
                                    decoration: InputDecoration(
                                      hintText: 'Enter benefit',
                                      hintStyle: TextStyle(color: Colors.grey[500]),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: BorderSide(color: Colors.grey[300]!),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: BorderSide(color: AppColors.primaryBlue),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: () {
                                    if (_otherBenefitController.text.trim().isNotEmpty) {
                                      setModalState(() {
                                        _selectedBenefits.add(_otherBenefitController.text.trim());
                                        _otherBenefitController.clear();
                                        _showOtherBenefitField = false;
                                      });
                                      setState(() {});
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                  ),
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                
                const SizedBox(height: 24),
                
                // Done Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      _showOtherBenefitField = false;
                      _otherBenefitController.clear();
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

  Future<void> _publishJobPosting() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate time selection
    if (_startTime.isAfter(_endTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Start time must be before end time'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if(_startTime.isAtSameMomentAs(_endTime)){
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Start time and end time must be different'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

      final now = DateTime.now();
  if (_endTime.isBefore(now)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('End time cannot be in the past'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

  if (_startTime.isBefore(now)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Start time cannot be in the past'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

    final jobPostingData = {
      "business": _selectedBusinessId,
      "title": _titleController.text,
      "description": _descriptionController.text,
      "job_date": DateFormat('yyyy-MM-dd').format(_postDate),
      "start_time": DateFormat('HH:mm:ss').format(_startTime),
      "end_time": DateFormat('HH:mm:ss').format(_endTime),
      "hourly_rate": _showHourlyRate ? _hourlyRateController.text : null,
      "per_delivery_rate":
          _showPerDeliveryRate ? _perDeliveryRateController.text : null,
      "complimentary_benefits": _selectedBenefits,
      "is_active": true,
    };

    // setState(() {
    //   _isLoading = true;
    // });

    try {
      final response = await http.post(
        Uri.parse(_apiUrlJobPosts),
        headers: _getAuthHeaders(),
        body: json.encode(jobPostingData),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Clear the form before navigation
        _titleController.clear();
        _descriptionController.clear();
        _hourlyRateController.clear();
        _perDeliveryRateController.clear();
        _selectedBenefits.clear();
        
        // Navigate directly without waiting for setState
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const JobSuccessPage()),
          (Route<dynamic> route) => false,
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to post job: ${response.statusCode}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'), 
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchAndStoreShopkeeperId() async {
    if (_authToken == null) return;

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
      }
    } catch (e) {
      debugPrint('Error fetching shopkeeper profile: $e');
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
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to load profile: ${response.statusCode}'),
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
            content: Text('Error loading profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }

  Future<Map<String, dynamic>?> _fetchSubscriptionStatus(int shopkeeperId) async {
    try {
      final url = Uri.parse(
        '${ApiConfig.baseUrl}/api/subscriptions/current/?shopkeeper_id=$shopkeeperId',
      );
      final response = await http.get(url, headers: _getAuthHeaders());

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to fetch subscription status: ${response.statusCode}',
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
            content: Text('Error fetching subscription: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }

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
              'Error checking instant job posting limits: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }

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
      if (mounted) {
        final shouldNavigate = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                'Subscription Required',
                style: TextStyle(color: AppColors.darkText),
              ),
              content: Text(
                message ??
                    'You currently have no active trial or subscription. Please subscribe to post jobs.',
                style: TextStyle(color: AppColors.darkText),
              ),
              actions: [
                TextButton(
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: AppColors.primaryBlue),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(false);
                  },
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('OK'),
                  onPressed: () {
                    Navigator.of(context).pop(true);
                  },
                ),
              ],
            );
          },
        );

        if (shouldNavigate == true) {
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => const SubscriptionPlansPage(),
            ),
          );

          if (result == true) {
            await _checkSubscriptionAndProceed();
          }
        }
      }
      return;
    }

    if (limitPlanType == 'BASIC') {
      if (postsToday < maxDailyPosts) {
        await _publishJobPosting();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
      return;
    }

    if (limitPlanType == 'PREMIUM') {
      if (postsToday < maxDailyPosts) {
        await _publishJobPosting();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
      return;
    }

    // Fallback for other plan types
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
        if (limitPlanType == 'BASIC' && postsToday < maxDailyPosts) {
          await _publishJobPosting();
        } else if (limitPlanType == 'BASIC' && postsToday >= maxDailyPosts) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        } else {
          await _publishJobPosting();
        }
        break;
      case 'PREMIUM':
        if (limitPlanType == 'PREMIUM' && postsToday < maxDailyPosts) {
          await _publishJobPosting();
        } else if (limitPlanType == 'PREMIUM' && postsToday >= maxDailyPosts) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    'You have reached your daily posting limit ($maxDailyPosts). You have posted $postsToday jobs today.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(message ?? 'Unable to verify daily posting limits.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
        break;
      default:
        if (mounted) {
          final shouldNavigate = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (BuildContext context) {
              return AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text(
                  'Subscription Required',
                  style: TextStyle(color: AppColors.darkText),
                ),
                content: const Text('Please subscribe to post jobs.'),
                actions: [
                  TextButton(
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: AppColors.primaryBlue),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop(false);
                    },
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('OK'),
                    onPressed: () {
                      Navigator.of(context).pop(true);
                    },
                  ),
                ],
              );
            },
          );

          if (shouldNavigate == true) {
            final result = await Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder: (context) => const SubscriptionPlansPage(),
              ),
            );

            if (result == true) {
              await _checkSubscriptionAndProceed();
            }
          }
        }
        break;
    }
  }

  bool _hasFeatureAccess(Map<String, dynamic> subscription, String feature) {
    final planType = subscription['plan_type'];
    final isActive = subscription['is_active'] ?? false;

    if (!isActive) return false;

    switch (planType) {
      case 'PREMIUM':
        return true;
      case 'BASIC':
        return ['instant_job_posting', 'basic_messaging'].contains(feature);
      default:
        return ['trial_job_posting'].contains(feature);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_authToken == null) {
      return Scaffold(
        backgroundColor: AppColors.lightGray,
        appBar: AppBar(
          title: const Text('Post Instant Job'),
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: const Center(
          child: Text('Please log in to create instant job postings'),
        ),
      );
    }

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.lightGray,
        appBar: AppBar(
          title: const Text('Post Instant Job'),
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryBlue),
          ),
        ),
      );
    }

   return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title:  Text('Post Instant Job',
            style: GoogleFonts.roboto(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color.fromARGB(255, 3, 106, 191),
        foregroundColor: Colors.white,
        elevation: 1,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Info card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF9E6),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFE6C200),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: Color(0xFF856404),
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Instant job for TODAY (${DateFormat('MMM d, yyyy').format(_postDate)})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF856404),
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Time Selection Section
              const Text(
                'Work Schedule',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C3E50),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFDDDDDD),
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _selectTime(context, true),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8F9FA),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: const Color(0xFFCED4DA),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.access_time,
                                  color: Color(0xFF495057),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Start Time',
                                      style: TextStyle(
                                        color: Color(0xFF6C757D),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      DateFormat('h:mm a').format(_startTime),
                                      style: const TextStyle(
                                        color: Color(0xFF212529),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _selectTime(context, false),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8F9FA),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: const Color(0xFFCED4DA),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.access_time,
                                  color: Color(0xFF495057),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'End Time',
                                      style: TextStyle(
                                        color: Color(0xFF6C757D),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      DateFormat('h:mm a').format(_endTime),
                                      style: const TextStyle(
                                        color: Color(0xFF212529),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Rate Fields Section
              const Text(
                'Compensation',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C3E50),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFDDDDDD),
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      if (_showHourlyRate)
                        TextFormField(
                          controller: _hourlyRateController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Hourly Rate (£)',
                            labelStyle: const TextStyle(
                              color: Color(0xFF495057),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFFCED4DA),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFFCED4DA),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFF495057),
                                width: 2,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            prefixIcon: const Icon(
                              Icons.euro_symbol,
                              color: Color(0xFF495057),
                            ),
                          ),
                          validator: (value) {
                            if (_showHourlyRate && (value == null || value.isEmpty)) {
                              return 'Please enter hourly rate';
                            }
                            if (value != null && value.isNotEmpty) {
                              final rate = double.tryParse(value);
                              if (rate == null || rate <= 0) {
                                return 'Please enter a valid rate';
                              }
                            }
                            return null;
                          },
                        ),
                      if (_showHourlyRate && _showPerDeliveryRate)
                        const SizedBox(height: 16),
                      if (_showPerDeliveryRate)
                        TextFormField(
                          controller: _perDeliveryRateController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Per Delivery Rate (£)',
                            labelStyle: const TextStyle(
                              color: Color(0xFF495057),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFFCED4DA),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFFCED4DA),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFF495057),
                                width: 2,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            prefixIcon: const Icon(
                              Icons.local_shipping_outlined,
                              color: Color(0xFF495057),
                            ),
                          ),
                          validator: (value) {
                            if (_showPerDeliveryRate && (value == null || value.isEmpty)) {
                              return 'Please enter per delivery rate';
                            }
                            if (value != null && value.isNotEmpty) {
                              final rate = double.tryParse(value);
                              if (rate == null || rate <= 0) {
                                return 'Please enter a valid rate';
                              }
                            }
                            return null;
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Description Section
              const Text(
                'Job Details',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C3E50),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFDDDDDD),
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextFormField(
                    controller: _descriptionController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Notes',
                      labelStyle: const TextStyle(
                        color: Color(0xFF495057),
                      ),
                      hintText: 'Enter job description and requirements',
                      hintStyle: const TextStyle(
                        color: Color(0xFFADB5BD),
                        fontSize: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: const BorderSide(
                          color: Color(0xFFCED4DA),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: const BorderSide(
                          color: Color(0xFFCED4DA),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: const BorderSide(
                          color: Color(0xFF495057),
                          width: 2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                    validator: (value) =>
                        value == null || value.isEmpty ? 'Please enter a description' : null,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Benefits Section
              const Text(
                'Additional Benefits',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C3E50),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFDDDDDD),
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_selectedBenefits.isEmpty)
                        Text(
                          'No benefits selected',
                          style: TextStyle(
                            color: const Color(0xFF6C757D).withOpacity(0.7),
                            fontSize: 14,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _selectedBenefits.map((benefit) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2C3E50),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                benefit,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _showBenefitsSelection,
                          icon: const Icon(
                            Icons.add,
                            size: 18,
                            color: Color(0xFF495057),
                          ),
                          label: const Text(
                            'Add Benefits',
                            style: TextStyle(
                              color: Color(0xFF495057),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: Color(0xFFCED4DA),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _checkSubscriptionAndProceed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2C3E50),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFFCED4DA),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    elevation: 0,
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
                          'POST INSTANT JOB',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
