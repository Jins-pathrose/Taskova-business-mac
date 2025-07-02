// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:jithin/Model/api_config.dart';
// import 'package:jithin/view/Jobpost/job_manage.dart';
// import 'package:jithin/view/Jobpost/subscription.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'package:intl/intl.dart';
// import 'package:http/http.dart' as http;

// class ScheduleJobPost extends StatefulWidget {
//   const ScheduleJobPost({super.key});
  
//   @override
//   _ScheduleJobPostState createState() => _ScheduleJobPostState(
    
//   );
  
// }

// class _ScheduleJobPostState extends State<ScheduleJobPost> {
//   final _formKey = GlobalKey<FormState>();
//   bool _isLoading = false;
//   bool _isLoadingBusinesses = true;
//   List<dynamic> _businesses = [];
//   int? _selectedBusinessId;
//   String? _authToken;
//   int? _shopkeeperId;

//   final _titleController = TextEditingController();
//   final _descriptionController = TextEditingController();
//   final _hourlyRateController = TextEditingController();
//   final _perDeliveryRateController = TextEditingController();
//   final List<String> _availableBenefits = ['Meals Provided', 'Fuel Allowance'];
//   final Set<String> _selectedBenefits = {};
//   final Map<String, String> _descriptionTemplates = {
//   'Standard Delivery Job': 'Responsible and punctual drivers needed for local deliveries. Ensure timely delivery and customer satisfaction.',
//   'Food Delivery': 'Deliver hot meals to customers in a timely manner. Must be familiar with local routes. Fuel and meals provided.',
//   'Grocery Delivery': 'Pick up and deliver grocery orders to customers. Maintain good communication and handle items with care.',
//   'Urgent Courier': 'Handle urgent package deliveries within the city. Must have a smartphone and knowledge of navigation apps.',
//   'Event Logistics': 'Assist with event-related pickups and deliveries such as equipment, catering, and décor. Flexibility is key.',
// };

//   DateTime _postDate = DateTime.now();
//   DateTime _startTime = DateTime(
//     DateTime.now().year,
//     DateTime.now().month,
//     DateTime.now().day,
//     9,
//     0,
//   );
//   DateTime _endTime = DateTime(
//     DateTime.now().year,
//     DateTime.now().month,
//     DateTime.now().day,
//     17,
//     0,
//   );

//   bool _showHourlyRate = true;
//   bool _showPerDeliveryRate = true;

//   final String _apiUrlBusinesses = ApiConfig.businesses;
//   final String _apiUrlJobPosts = ApiConfig.jobposts;

//   @override
//   void initState() {
//     super.initState();
//     _loadToken().then((_) {
//       _fetchBusinesses();
//       _fetchAndStoreShopkeeperId();
//     });
//   }

//   @override
//   void dispose() {
//     _titleController.dispose();
//     _descriptionController.dispose();
//     _hourlyRateController.dispose();
//     _perDeliveryRateController.dispose();
//     super.dispose();
//   }

//   Future<void> _loadToken() async {
//     try {
//       final prefs = await SharedPreferences.getInstance();
//       setState(() {
//         _authToken = prefs.getString('access_token');
//       });
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Failed to load token: ${e.toString()}')),
//         );
//       }
//     }
//   }

//   Map<String, String> _getAuthHeaders() {
//     return {
//       'Authorization': 'Bearer $_authToken',
//       'Content-Type': 'application/json',
//     };
//   }

//   Future<void> _fetchBusinesses() async {
//     if (_authToken == null) {
//       if (mounted) {
//         setState(() {
//           _isLoadingBusinesses = false;
//         });
//       }
//       return;
//     }

//     try {
//       final response = await http.get(
//         Uri.parse(_apiUrlBusinesses),
//         headers: _getAuthHeaders(),
//       );

//       if (response.statusCode == 200) {
//         final data = json.decode(response.body);
//         if (mounted) {
//           setState(() {
//             _businesses = data;
//             if (_businesses.isNotEmpty) {
//               _selectedBusinessId = _businesses[0]['id'];
//             }
//           });
//         }
//       } else {
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text(
//                 'Failed to fetch businesses: ${response.statusCode}',
//               ),
//             ),
//           );
//         }
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Error fetching businesses: ${e.toString()}')),
//         );
//       }
//     } finally {
//       if (mounted) {
//         setState(() {
//           _isLoadingBusinesses = false;
//         });
//       }
//     }
//   }

//   Future<void> _selectTime(BuildContext context, bool isStartTime) async {
//     TimeOfDay initialTime =
//         isStartTime
//             ? TimeOfDay.fromDateTime(_startTime)
//             : TimeOfDay.fromDateTime(_endTime);

//     final TimeOfDay? picked = await showTimePicker(
//       context: context,
//       initialTime: initialTime,
//     );

//     if (picked != null && mounted) {
//       setState(() {
//         if (isStartTime) {
//           _startTime = DateTime(
//             _postDate.year,
//             _postDate.month,
//             _postDate.day,
//             picked.hour,
//             picked.minute,
//           );
//         } else {
//           _endTime = DateTime(
//             _postDate.year,
//             _postDate.month,
//             _postDate.day,
//             picked.hour,
//             picked.minute,
//           );
//         }
//       });
//     }
//   }

//   Future<void> _selectDate(BuildContext context) async {
//     final DateTime? picked = await showDatePicker(
//       context: context,
//       initialDate: _postDate,
//       firstDate: DateTime.now(),
//       lastDate: DateTime.now().add(const Duration(days: 7)),
//     );

//     if (picked != null && mounted) {
//       setState(() {
//         _postDate = picked;
//         _startTime = DateTime(
//           picked.year,
//           picked.month,
//           picked.day,
//           _startTime.hour,
//           _startTime.minute,
//         );
//         _endTime = DateTime(
//           picked.year,
//           picked.month,
//           picked.day,
//           _endTime.hour,
//           _endTime.minute,
//         );
//       });
//     }
//   }

//   Future<void> _publishJobPosting() async {
//     if (!_formKey.currentState!.validate()) return;

//     // Validate time selection
//     if (_startTime.isAfter(_endTime)) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Start time must be before end time')),
//       );
//       return;
//     }

//     final jobPostingData = {
//       "business": _selectedBusinessId,
//       "title": _titleController.text,
//       "description": _descriptionController.text,
//       "job_date": DateFormat('yyyy-MM-dd').format(_postDate),
//       "start_time": DateFormat('HH:mm:ss').format(_startTime),
//       "end_time": DateFormat('HH:mm:ss').format(_endTime),
//       "hourly_rate": _showHourlyRate ? _hourlyRateController.text : null,
//       "per_delivery_rate":
//           _showPerDeliveryRate ? _perDeliveryRateController.text : null,
// "complimentary_benefits": [],
//       "is_active": true,
//     };

//     setState(() {
//       _isLoading = true;
//     });

//     try {
//       final response = await http.post(
//         Uri.parse(_apiUrlJobPosts),
//         headers: _getAuthHeaders(),
//         body: json.encode(jobPostingData),
//       );

//       if (mounted) {
//         if (response.statusCode == 200 || response.statusCode == 201) {
//           // Use pushReplacement to prevent going back to this screen
//           Navigator.of(context).pushReplacement(
//             MaterialPageRoute(builder: (context) => const JobManagementPage()),
//           );
//         } else {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text('Failed to post job: ${response.statusCode}'),
//             ),
//           );
//         }
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(
//           context,
//         ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
//       }
//     } finally {
//       if (mounted) {
//         setState(() {
//           _isLoading = false;
//         });
//       }
//     }
//   }

//   Future<void> _fetchAndStoreShopkeeperId() async {
//     if (_authToken == null) return;

//     try {
//       final url = Uri.parse('${ApiConfig.baseUrl}/api/shopkeeper/profile/');
//       final response = await http.get(url, headers: _getAuthHeaders());

//       if (response.statusCode == 200) {
//         final data = json.decode(response.body);
//         final profileId = data['personal_profile']?['id'];
//         if (mounted && profileId != null) {
//           setState(() {
//             _shopkeeperId = profileId;
//           });
//         }
//       }
//     } catch (e) {
//       // Handle error silently or log it
//       debugPrint('Error fetching shopkeeper profile: $e');
//     }
//   }

//   Future<int?> _fetchShopkeeperProfileId() async {
//     // Return stored ID if available
//     if (_shopkeeperId != null) {
//       return _shopkeeperId;
//     }

//     try {
//       final url = Uri.parse('${ApiConfig.baseUrl}/api/shopkeeper/profile/');
//       final response = await http.get(url, headers: _getAuthHeaders());

//       if (response.statusCode == 200) {
//         final data = json.decode(response.body);
//         final profileId = data['personal_profile']?['id'];

//         // Store the ID for future use
//         if (mounted && profileId != null) {
//           setState(() {
//             _shopkeeperId = profileId;
//           });
//         }

//         return profileId;
//       } else {
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text('Failed to load profile: ${response.statusCode}'),
//             ),
//           );
//         }
//         return null;
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Error loading profile: ${e.toString()}')),
//         );
//       }
//       return null;
//     }
//   }

//   // Replace your existing _fetchSubscriptionStatus and _checkSubscriptionAndProceed methods with these updated versions

//   Future<Map<String, dynamic>?> _fetchSubscriptionStatus(
//     int shopkeeperId,
//   ) async {
//     try {
//       final url = Uri.parse(
//         '${ApiConfig.baseUrl}/api/subscriptions/current/?shopkeeper_id=$shopkeeperId',
//       );
//       final response = await http.get(url, headers: _getAuthHeaders());

//       if (response.statusCode == 200) {
//         return json.decode(response.body);
//       } else {
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text(
//                 'Failed to fetch subscription status: ${response.statusCode}',
//               ),
//             ),
//           );
//         }
//         return null;
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Error fetching subscription: ${e.toString()}'),
//           ),
//         );
//       }
//       return null;
//     }
//   }

//   Future<Map<String, dynamic>?> _checkJobPostingLimits() async {
//     try {
//       final url = Uri.parse('${ApiConfig.baseUrl}/api/job-posts/create/');
//       final response = await http.get(url, headers: _getAuthHeaders());

//       if (response.statusCode == 200) {
//         return json.decode(response.body);
//       } else {
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text(
//                 'Failed to check job posting limits: ${response.statusCode}',
//               ),
//             ),
//           );
//         }
//         return null;
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Error checking job posting limits: ${e.toString()}'),
//           ),
//         );
//       }
//       return null;
//     }
//   }

//   Future<void> _checkSubscriptionAndProceed() async {
//     // First check the job creation API directly
//     final jobLimits = await _checkJobPostingLimits();
//     if (jobLimits == null) return;

//     final status = jobLimits['status'];
//     final message = jobLimits['message'];
//     final limitPlanType = jobLimits['plan_type'];
//     final maxScheduledJobs = jobLimits['max_scheduled_jobs'] ?? 0;
//     final scheduledJobsCount = jobLimits['scheduled_jobs_count'] ?? 0;

//     // Handle different plan types from job creation API
//     if (limitPlanType == 'TRIAL') {
//       // Trial users can post jobs directly - no message needed
//       await _publishJobPosting();
//       return;
//     }

//     if (limitPlanType == 'NONE') {
//       // User has no subscription - show popup
//       if (mounted) {
//         final shouldNavigate = await showDialog<bool>(
//           context: context,
//           barrierDismissible: false,
//           builder: (BuildContext context) {
//             return AlertDialog(
//               title: const Text('Subscription Required'),
//               content: Text(
//                 message ??
//                     'You currently have no active trial or subscription. Please subscribe to post jobs.',
//               ),
//               actions: [
//                 TextButton(
//                   child: const Text('Cancel'),
//                   onPressed: () {
//                     Navigator.of(context).pop(false);
//                   },
//                 ),
//                 ElevatedButton(
//                   child: const Text('OK'),
//                   onPressed: () {
//                     Navigator.of(context).pop(true);
//                   },
//                 ),
//               ],
//             );
//           },
//         );

//         if (shouldNavigate == true) {
//           final result = await Navigator.push<bool>(
//             context,
//             MaterialPageRoute(
//               builder: (context) => const SubscriptionPlansPage(),
//             ),
//           );

//           if (result == true) {
//             await _checkSubscriptionAndProceed();
//           }
//         }
//       }
//       return;
//     }

//     if (limitPlanType == 'PREMIUM') {
//       // Premium users - check scheduling limits
//       if (scheduledJobsCount < maxScheduledJobs) {
//         await _publishJobPosting();
//       } else {
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text(
//                 'You have reached your scheduled jobs limit ($maxScheduledJobs). You currently have $scheduledJobsCount scheduled jobs.',
//               ),
//               backgroundColor: Colors.red,
//             ),
//           );
//         }
//       }
//       return;
//     }

//     if (limitPlanType == 'BASIC') {
//       // Basic users need to upgrade
//       if (mounted) {
//         final shouldNavigate = await showDialog<bool>(
//           context: context,
//           barrierDismissible: false,
//           builder: (BuildContext context) {
//             return AlertDialog(
//               title: const Text('Premium Required'),
//               content: const Text(
//                 'Schedule job posting is only available for Premium subscribers. Please upgrade to Premium.',
//               ),
//               actions: [
//                 TextButton(
//                   child: const Text('Cancel'),
//                   onPressed: () {
//                     Navigator.of(context).pop(false);
//                   },
//                 ),
//                 ElevatedButton(
//                   child: const Text('OK'),
//                   onPressed: () {
//                     Navigator.of(context).pop(true);
//                   },
//                 ),
//               ],
//             );
//           },
//         );

//         if (shouldNavigate == true) {
//           final result = await Navigator.push<bool>(
//             context,
//             MaterialPageRoute(
//               builder: (context) => const SubscriptionPlansPage(),
//             ),
//           );

//           if (result == true) {
//             await _checkSubscriptionAndProceed();
//           }
//         }
//       }
//       return;
//     }

//     // If we reach here, we need to check subscription status for other plan types
//     int? shopkeeperId = _shopkeeperId;
//     if (shopkeeperId == null) {
//       shopkeeperId = await _fetchShopkeeperProfileId();
//       if (shopkeeperId == null) return;
//     }

//     final subscription = await _fetchSubscriptionStatus(shopkeeperId);
//     if (subscription == null) return;

//     final planType = subscription['plan_type'];

//     switch (planType) {
//       case 'TRIAL':
//         // Trial users can post jobs
//         await _publishJobPosting();
//         break;

//       case 'PREMIUM':
//         // Check if premium user has reached scheduling limits
//         if (limitPlanType == 'PREMIUM' &&
//             scheduledJobsCount < maxScheduledJobs) {
//           await _publishJobPosting();
//         } else if (limitPlanType == 'PREMIUM' &&
//             scheduledJobsCount >= maxScheduledJobs) {
//           if (mounted) {
//             ScaffoldMessenger.of(context).showSnackBar(
//               SnackBar(
//                 content: Text(
//                   'You have reached your scheduled jobs limit ($maxScheduledJobs). You currently have $scheduledJobsCount scheduled jobs.',
//                 ),
//                 backgroundColor: Colors.red,
//               ),
//             );
//           }
//         } else {
//           if (mounted) {
//             ScaffoldMessenger.of(context).showSnackBar(
//               SnackBar(
//                 content: Text(message ?? 'Unable to verify scheduling limits.'),
//                 backgroundColor: Colors.orange,
//               ),
//             );
//           }
//         }
//         break;

//       case 'BASIC':
//       default:
//         // Basic users need to upgrade
//         if (mounted) {
//           final shouldNavigate = await showDialog<bool>(
//             context: context,
//             barrierDismissible: false,
//             builder: (BuildContext context) {
//               return AlertDialog(
//                 title: const Text('Premium Required'),
//                 content: const Text(
//                   'Schedule job posting is only available for Premium subscribers. Please upgrade to Premium.',
//                 ),
//                 actions: [
//                   TextButton(
//                     child: const Text('Cancel'),
//                     onPressed: () {
//                       Navigator.of(context).pop(false);
//                     },
//                   ),
//                   ElevatedButton(
//                     child: const Text('OK'),
//                     onPressed: () {
//                       Navigator.of(context).pop(true);
//                     },
//                   ),
//                 ],
//               );
//             },
//           );

//           if (shouldNavigate == true) {
//             final result = await Navigator.push<bool>(
//               context,
//               MaterialPageRoute(
//                 builder: (context) => const SubscriptionPlansPage(),
//               ),
//             );

//             if (result == true) {
//               await _checkSubscriptionAndProceed();
//             }
//           }
//         }
//         break;
//     }
//   }

//   // Helper method to check specific features based on plan type
//   bool _hasFeatureAccess(Map<String, dynamic> subscription, String feature) {
//     final planType = subscription['plan_type'];
//     final isActive = subscription['is_active'] ?? false;

//     if (!isActive) return false;

//     // Define feature access based on plan type
//     switch (planType) {
//       case 'PREMIUM':
//         return true; // Premium has access to all features
//       case 'BASIC':
//         // Define basic plan limitations here
//         return ['basic_job_posting', 'basic_messaging'].contains(feature);
//       default:
//         // Trial users get limited access
//         return ['trial_job_posting'].contains(feature);
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     if (_authToken == null) {
//       return Scaffold(
//         appBar: AppBar(title: const Text('Create Job Post')),
//         body: const Center(child: Text('Please log in to create job postings')),
//       );
//     }

//     if (_isLoading) {
//       return Scaffold(
//         appBar: AppBar(title: const Text('Create Job Post')),
//         body: const Center(child: CircularProgressIndicator()),
//       );
//     }

//     return Scaffold(
//       appBar: AppBar(title: const Text('Create Job Post')),
//       body: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Form(
//           key: _formKey,
//           child: SingleChildScrollView(
//             child: Column(
//               children: [
//                 // 
//                 const SizedBox(height: 16),

                
//                 TextFormField(
//                   controller: _titleController,
//                   decoration: const InputDecoration(labelText: 'Job Title'),
//                   validator:
//                       (value) =>
//                           value == null || value.isEmpty
//                               ? 'Please enter a job title'
//                               : null,
//                 ),
//                 const SizedBox(height: 16),
//                 TextFormField(
//                   controller: _descriptionController,
//                   decoration: const InputDecoration(labelText: 'Description'),
//                   maxLines: 3,
//                   validator:
//                       (value) =>
//                           value == null || value.isEmpty
//                               ? 'Please enter a description'
//                               : null,
//                 ),
//                 const SizedBox(height: 16),
//                 DropdownButtonFormField<String>(
//   decoration: const InputDecoration(labelText: 'Choose Description Template'),
//   items: _descriptionTemplates.keys.map((String title) {
//     return DropdownMenuItem<String>(
//       value: title,
//       child: Text(title),
//     );
//   }).toList(),
//   onChanged: (String? selectedTitle) {
//     if (selectedTitle != null) {
//       setState(() {
//         _descriptionController.text = _descriptionTemplates[selectedTitle]!;
//       });
//     }
//   },
// ),
// const SizedBox(height: 16),
// Row(mainAxisAlignment: MainAxisAlignment.center,
//   children: [
//     Icon(Icons.info_outline, color: Colors.blueGrey[200]),
//     Text('(You can only select upto seven days)',style: TextStyle(color: Colors.blueGrey[200],),)  
//   ],
// ),
// const SizedBox(height:30),
//                 Card(
//                   child: ListTile(
//                     title: Text(
//                       'Date: ${DateFormat('MMM d, yyyy').format(_postDate)}',
//                     ),
//                     trailing: const Icon(Icons.calendar_today),
//                     onTap: () => _selectDate(context),
//                   ),
//                 ),
//                 const SizedBox(height: 8),
//                 Row(
//                   children: [
//                     Expanded(
//                       child: Card(
//                         child: ListTile(
//                           title: Text(
//                             'Start: ${DateFormat('h:mm a').format(_startTime)}',
//                           ),
//                           trailing: const Icon(Icons.access_time),
//                           onTap: () => _selectTime(context, true),
//                         ),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: Card(
//                         child: ListTile(
//                           title: Text(
//                             'End: ${DateFormat('h:mm a').format(_endTime)}',
//                           ),
//                           trailing: const Icon(Icons.access_time),
//                           onTap: () => _selectTime(context, false),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 16),
//                 if (_showHourlyRate)
//                   TextFormField(
//                     controller: _hourlyRateController,
//                     decoration: const InputDecoration(
//                       labelText: 'Hourly Rate (£)',
//                     ),
//                     keyboardType: TextInputType.number,
//                     validator: (value) {
//                       if (_showHourlyRate && (value == null || value.isEmpty)) {
//                         return 'Please enter hourly rate';
//                       }
//                       if (value != null && value.isNotEmpty) {
//                         final rate = double.tryParse(value);
//                         if (rate == null || rate <= 0) {
//                           return 'Please enter a valid rate';
//                         }
//                       }
//                       return null;
//                     },
//                   ),
//                 const SizedBox(height: 16),
//                 if (_showPerDeliveryRate)
//                   TextFormField(
//                     controller: _perDeliveryRateController,
//                     decoration: const InputDecoration(
//                       labelText: 'Per Delivery Rate (£)',
//                     ),
//                     keyboardType: TextInputType.number,
//                     validator: (value) {
//                       if (_showPerDeliveryRate &&
//                           (value == null || value.isEmpty)) {
//                         return 'Please enter per delivery rate';
//                       }
//                       if (value != null && value.isNotEmpty) {
//                         final rate = double.tryParse(value);
//                         if (rate == null || rate <= 0) {
//                           return 'Please enter a valid rate';
//                         }
//                       }
//                       return null;
//                     },
//                   ),
//                   const SizedBox(height: 16),
// Align(
//   alignment: Alignment.centerLeft,
//   child: Text(
//     'Complimentary Benefits',
//     style: TextStyle(fontWeight: FontWeight.bold),
//   ),
// ),
// ..._availableBenefits.map((benefit) {
//   return CheckboxListTile(
//     title: Text(benefit),
//     value: _selectedBenefits.contains(benefit),
//     onChanged: (bool? selected) {
//       setState(() {
//         if (selected == true) {
//           _selectedBenefits.add(benefit);
//         } else {
//           _selectedBenefits.remove(benefit);
//         }
//       });
//     },
//   );
// }).toList(),

//                 const SizedBox(height: 32),
//                 SizedBox(
//                   width: double.infinity,
//                   height: 50,
//                   child: ElevatedButton(
//                     onPressed: _isLoading ? null : _checkSubscriptionAndProceed,
//                     child:
//                         _isLoading
//                             ? const SizedBox(
//                               height: 20,
//                               width: 20,
//                               child: CircularProgressIndicator(strokeWidth: 2),
//                             )
                            
//                             : const Text('PUBLISH JOB'),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }


import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/Model/colors.dart';
import 'package:jithin/view/Jobpost/job_manage.dart';
import 'package:jithin/view/Jobpost/subscription.dart';
import 'package:shared_preferences/shared_preferences.dart';

 
class ScheduleJobPost extends StatefulWidget {
  const ScheduleJobPost({super.key});
  
  @override
  _ScheduleJobPostState createState() => _ScheduleJobPostState();
}

class _ScheduleJobPostState extends State<ScheduleJobPost> {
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
  final List<String> _availableBenefits = ['Meals Provided', 'Fuel Allowance'];
  final Set<String> _selectedBenefits = {};
  final Map<String, String> _descriptionTemplates = {
    'Standard Delivery Job': 'Responsible and punctual drivers needed for local deliveries. Ensure timely delivery and customer satisfaction.',
    'Food Delivery': 'Deliver hot meals to customers in a timely manner. Must be familiar with local routes. Fuel and meals provided.',
    'Grocery Delivery': 'Pick up and deliver grocery orders to customers. Maintain good communication and handle items with care.',
    'Urgent Courier': 'Handle urgent package deliveries within the city. Must have a smartphone and knowledge of navigation apps.',
    'Event Logistics': 'Assist with event-related pickups and deliveries such as equipment, catering, and décor. Flexibility is key.',
  };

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

  // Your existing methods would go here...
 
//   bool _showPerDeliveryRate = true;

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
    _titleController.dispose();
    _descriptionController.dispose();
    _hourlyRateController.dispose();
    _perDeliveryRateController.dispose();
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
        isStartTime
            ? TimeOfDay.fromDateTime(_startTime)
            : TimeOfDay.fromDateTime(_endTime);

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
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

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _postDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );

    if (picked != null && mounted) {
      setState(() {
        _postDate = picked;
        _startTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _startTime.hour,
          _startTime.minute,
        );
        _endTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _endTime.hour,
          _endTime.minute,
        );
      });
    }
  }

  Future<void> _publishJobPosting() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate time selection
    if (_startTime.isAfter(_endTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Start time must be before end time')),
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
"complimentary_benefits": [],
      "is_active": true,
    };

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.post(
        Uri.parse(_apiUrlJobPosts),
        headers: _getAuthHeaders(),
        body: json.encode(jobPostingData),
      );

      if (mounted) {
        if (response.statusCode == 200 || response.statusCode == 201) {
          // Use pushReplacement to prevent going back to this screen
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const JobManagementPage()),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to post job: ${response.statusCode}'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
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
      // Handle error silently or log it
      debugPrint('Error fetching shopkeeper profile: $e');
    }
  }

  Future<int?> _fetchShopkeeperProfileId() async {
    // Return stored ID if available
    if (_shopkeeperId != null) {
      return _shopkeeperId;
    }

    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/api/shopkeeper/profile/');
      final response = await http.get(url, headers: _getAuthHeaders());

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final profileId = data['personal_profile']?['id'];

        // Store the ID for future use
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
            ),
          );
        }
        return null;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading profile: ${e.toString()}')),
        );
      }
      return null;
    }
  }

  // Replace your existing _fetchSubscriptionStatus and _checkSubscriptionAndProceed methods with these updated versions

  Future<Map<String, dynamic>?> _fetchSubscriptionStatus(
    int shopkeeperId,
  ) async {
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
          ),
        );
      }
      return null;
    }
  }

  Future<Map<String, dynamic>?> _checkJobPostingLimits() async {
    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/api/job-posts/create/');
      final response = await http.get(url, headers: _getAuthHeaders());

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to check job posting limits: ${response.statusCode}',
              ),
            ),
          );
        }
        return null;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error checking job posting limits: ${e.toString()}'),
          ),
        );
      }
      return null;
    }
  }

  Future<void> _checkSubscriptionAndProceed() async {
    // First check the job creation API directly
    final jobLimits = await _checkJobPostingLimits();
    if (jobLimits == null) return;

    final status = jobLimits['status'];
    final message = jobLimits['message'];
    final limitPlanType = jobLimits['plan_type'];
    final maxScheduledJobs = jobLimits['max_scheduled_jobs'] ?? 0;
    final scheduledJobsCount = jobLimits['scheduled_jobs_count'] ?? 0;

    // Handle different plan types from job creation API
    if (limitPlanType == 'TRIAL') {
      // Trial users can post jobs directly - no message needed
      await _publishJobPosting();
      return;
    }

    if (limitPlanType == 'NONE') {
      // User has no subscription - show popup
      if (mounted) {
        final shouldNavigate = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Subscription Required'),
              content: Text(
                message ??
                    'You currently have no active trial or subscription. Please subscribe to post jobs.',
              ),
              actions: [
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () {
                    Navigator.of(context).pop(false);
                  },
                ),
                ElevatedButton(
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

    if (limitPlanType == 'PREMIUM') {
      // Premium users - check scheduling limits
      if (scheduledJobsCount < maxScheduledJobs) {
        await _publishJobPosting();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You have reached your scheduled jobs limit ($maxScheduledJobs). You currently have $scheduledJobsCount scheduled jobs.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
      return;
    }

    if (limitPlanType == 'BASIC') {
      // Basic users need to upgrade
      if (mounted) {
        final shouldNavigate = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Premium Required'),
              content: const Text(
                'Schedule job posting is only available for Premium subscribers. Please upgrade to Premium.',
              ),
              actions: [
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () {
                    Navigator.of(context).pop(false);
                  },
                ),
                ElevatedButton(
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

    // If we reach here, we need to check subscription status for other plan types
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
        // Trial users can post jobs
        await _publishJobPosting();
        break;

      case 'PREMIUM':
        // Check if premium user has reached scheduling limits
        if (limitPlanType == 'PREMIUM' &&
            scheduledJobsCount < maxScheduledJobs) {
          await _publishJobPosting();
        } else if (limitPlanType == 'PREMIUM' &&
            scheduledJobsCount >= maxScheduledJobs) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'You have reached your scheduled jobs limit ($maxScheduledJobs). You currently have $scheduledJobsCount scheduled jobs.',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(message ?? 'Unable to verify scheduling limits.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
        break;

      case 'BASIC':
      default:
        // Basic users need to upgrade
        if (mounted) {
          final shouldNavigate = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text('Premium Required'),
                content: const Text(
                  'Schedule job posting is only available for Premium subscribers. Please upgrade to Premium.',
                ),
                actions: [
                  TextButton(
                    child: const Text('Cancel'),
                    onPressed: () {
                      Navigator.of(context).pop(false);
                    },
                  ),
                  ElevatedButton(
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

  // Helper method to check specific features based on plan type
  bool _hasFeatureAccess(Map<String, dynamic> subscription, String feature) {
    final planType = subscription['plan_type'];
    final isActive = subscription['is_active'] ?? false;

    if (!isActive) return false;

    // Define feature access based on plan type
    switch (planType) {
      case 'PREMIUM':
        return true; // Premium has access to all features
      case 'BASIC':
        // Define basic plan limitations here
        return ['basic_job_posting', 'basic_messaging'].contains(feature);
      default:
        // Trial users get limited access
        return ['trial_job_posting'].contains(feature);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_authToken == null) {
      return Scaffold(
        backgroundColor: AppColors.lightBlue,
        appBar: _buildAppBar(),
        body: const Center(
          child: Text(
            'Please log in to create job postings',
            style: TextStyle(color: AppColors.darkText, fontSize: 16),
          ),
        ),
      );
    }

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.lightBlue,
        appBar: _buildAppBar(),
        body: const Center(
          child: CircularProgressIndicator(
            color: AppColors.primaryBlue,
            strokeWidth: 3,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.lightBlue,
      appBar: _buildAppBar(),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildFormCard([
                _buildTextField(
                  controller: _titleController,
                  label: 'Job Title',
                  icon: Icons.work_outline,
                  validator: (value) => value?.isEmpty == true ? 'Required' : null,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  controller: _descriptionController,
                  label: 'Description',
                  icon: Icons.description_outlined,
                  maxLines: 3,
                  validator: (value) => value?.isEmpty == true ? 'Required' : null,
                ),
                const SizedBox(height: 16),
                _buildTemplateDropdown(),
              ]),
              
              const SizedBox(height: 20),
              
              _buildFormCard([
                _buildSectionTitle('Schedule', Icons.schedule),
                const SizedBox(height: 12),
                _buildDateTimeCard(),
                const SizedBox(height: 8),
                _buildInfoText('You can schedule up to 7 days in advance'),
              ]),
              
              const SizedBox(height: 20),
              
              _buildFormCard([
                _buildSectionTitle('Payment', Icons.payments_outlined),
                const SizedBox(height: 12),
                if (_showHourlyRate) ...[
                  _buildTextField(
                    controller: _hourlyRateController,
                    label: 'Hourly Rate (£)',
                    icon: Icons.attach_money,
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value?.isEmpty == true) return 'Required';
                      final rate = double.tryParse(value!);
                      if (rate == null || rate <= 0) return 'Invalid rate';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                if (_showPerDeliveryRate)
                  _buildTextField(
                    controller: _perDeliveryRateController,
                    label: 'Per Delivery Rate (£)',
                    icon: Icons.local_shipping_outlined,
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value?.isEmpty == true) return 'Required';
                      final rate = double.tryParse(value!);
                      if (rate == null || rate <= 0) return 'Invalid rate';
                      return null;
                    },
                  ),
              ]),
              
              const SizedBox(height: 20),
              
              _buildFormCard([
                _buildSectionTitle('Benefits', Icons.card_giftcard_outlined),
                const SizedBox(height: 8),
                ..._buildBenefitsList(),
              ]),
              
              const SizedBox(height: 32),
              _buildPublishButton(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text(
        'Create Job Post',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
      ),
      backgroundColor: AppColors.primaryBlue,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
    );
  }

  Widget _buildFormCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.secondaryBlue, size: 20),
        labelStyle: TextStyle(color: AppColors.darkText.withOpacity(0.7)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.borderGray),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.borderGray),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.secondaryBlue, width: 2),
        ),
        filled: true,
        fillColor: AppColors.lightGray,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  Widget _buildTemplateDropdown() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderGray),
        color: AppColors.lightGray,
      ),
      child: DropdownButtonFormField<String>(
        decoration: InputDecoration(
          labelText: 'Quick Templates',
          prefixIcon: const Icon(Icons.temple_buddhist_outlined, color: AppColors.secondaryBlue, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          labelStyle: TextStyle(color: AppColors.darkText.withOpacity(0.7)),
        ),
        items: _descriptionTemplates.keys.map((String title) {
          return DropdownMenuItem<String>(
            value: title,
            child: Text(title, style: const TextStyle(fontSize: 14)),
          );
        }).toList(),
        onChanged: (String? selectedTitle) {
          if (selectedTitle != null) {
            setState(() {
              _descriptionController.text = _descriptionTemplates[selectedTitle]!;
            });
          }
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryBlue, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryBlue,
          ),
        ),
      ],
    );
  }

  Widget _buildDateTimeCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.lightBlue,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderGray),
      ),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.calendar_today, color: AppColors.secondaryBlue, size: 20),
            title: Text(
              DateFormat('EEEE, MMM d, yyyy').format(_postDate),
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.secondaryBlue),
            onTap: () => _selectDate(context),
            dense: true,
          ),
          const Divider(height: 1, color: AppColors.borderGray),
          Row(
            children: [
              Expanded(
                child: ListTile(
                  leading: const Icon(Icons.access_time, color: AppColors.secondaryBlue, size: 20),
                  title: Text(
                    DateFormat('h:mm a').format(_startTime),
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text('Start', style: TextStyle(fontSize: 12)),
                  onTap: () => _selectTime(context, true),
                  dense: true,
                ),
              ),
              Container(width: 1, height: 40, color: AppColors.borderGray),
              Expanded(
                child: ListTile(
                  leading: const Icon(Icons.access_time_filled, color: AppColors.secondaryBlue, size: 20),
                  title: Text(
                    DateFormat('h:mm a').format(_endTime),
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text('End', style: TextStyle(fontSize: 12)),
                  onTap: () => _selectTime(context, false),
                  dense: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoText(String text) {
    return Row(
      children: [
        Icon(Icons.info_outline, size: 16, color: AppColors.secondaryBlue.withOpacity(0.7)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.darkText.withOpacity(0.6),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBenefitsList() {
    return _availableBenefits.map((benefit) {
      return Container(
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: _selectedBenefits.contains(benefit) 
              ? AppColors.lightBlue 
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: CheckboxListTile(
          title: Text(
            benefit,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          value: _selectedBenefits.contains(benefit),
          onChanged: (bool? selected) {
            setState(() {
              if (selected == true) {
                _selectedBenefits.add(benefit);
              } else {
                _selectedBenefits.remove(benefit);
              }
            });
          },
          activeColor: AppColors.primaryBlue,
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        ),
      );
    }).toList();
  }

  Widget _buildPublishButton() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryBlue, AppColors.secondaryBlue],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _checkSubscriptionAndProceed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.publish, color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'PUBLISH JOB',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}