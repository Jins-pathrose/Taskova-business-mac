import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/view/Specific_detailed/applied_job.dart';
import 'package:shared_preferences/shared_preferences.dart';


class JobPostDetailsPage extends StatefulWidget {
  final int jobId;

  const JobPostDetailsPage({super.key, required this.jobId});

  @override
  State<JobPostDetailsPage> createState() => _JobPostDetailsPageState();
}

class _JobPostDetailsPageState extends State<JobPostDetailsPage>
    with SingleTickerProviderStateMixin {
  final String baseUrl = dotenv.env['BASE_URL'] ?? '';
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? jobData;
  String? _authToken;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadTokenAndFetchJobDetails();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTokenAndFetchJobDetails() async {
    final prefs = await SharedPreferences.getInstance();
    _authToken = prefs.getString('access_token');

    if (_authToken == null) {
      setState(() {
        _errorMessage = "Not logged in.";
        _isLoading = false;
      });
      return;
    }

    await fetchJobDetails();
  }

  Map<String, String> _getAuthHeaders() {
    return {
      'Authorization': 'Bearer $_authToken',
      'Content-Type': 'application/json',
    };
  }

  Future<void> fetchJobDetails() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/job-posts/${widget.jobId}/'),
        headers: _getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          jobData = data;
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage =
              'Failed to load job details. Status code: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // ✅ Add this line
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.white, // (optional) make AppBar white
        elevation: 0, // (optional) remove shadow
        title: Image.asset(
          'assets/taskova-logo.png',
          height: 55,
          fit: BoxFit.contain,
        ),
      ),
      body:
          _isLoading
              ? Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    "Please check your internet connection and try again.",
                    style: TextStyle(color: Colors.red, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
              : jobData == null
              ? Center(child: Text("Failed to load data"))
              : Column(
                children: [
                  // Job Details Section (Always visible at top)
                  Container(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Card(
                          color: Colors.white,
                          elevation: 0.5,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // TITLE
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        jobData!['title'],
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                    

                                    _buildBusinessImage(
                                      jobData!['business_detail']?['image'],
                                    ),
                                  ],
                                ),

                                SizedBox(height: 12),

                                // ROW 1 → Hourly & Per Delivery
                                Row(
                                  children: [
                                    if (jobData!['hourly_rate'] != null &&
                                        jobData!['hourly_rate']
                                            .toString()
                                            .trim()
                                            .isNotEmpty)
                                      Expanded(
                                        child: _buildInfoRow(
                                          Icons.timer_outlined,
                                          "£${jobData!['hourly_rate']} per hour",
                                        ),
                                      ),

                                    if (jobData!['hourly_rate'] != null &&
                                        jobData!['hourly_rate']
                                            .toString()
                                            .trim()
                                            .isNotEmpty &&
                                        jobData!['per_delivery_rate'] != null &&
                                        jobData!['per_delivery_rate']
                                            .toString()
                                            .trim()
                                            .isNotEmpty)
                                      SizedBox(width: 12),

                                    if (jobData!['per_delivery_rate'] != null &&
                                        jobData!['per_delivery_rate']
                                            .toString()
                                            .trim()
                                            .isNotEmpty)
                                      Expanded(
                                        child: _buildInfoRow(
                                          Icons.local_shipping_outlined,
                                          "£${jobData!['per_delivery_rate']} per delivery",
                                        ),
                                      ),
                                  ],
                                ),

                                SizedBox(height: 12),

                                // ROW 2 → Date & Time
                                Row(
                                  children: [
                                    // DATE
                                    _buildInfoRow(
                                      Icons.calendar_today_outlined,
                                      jobData!['job_date'],
                                    ),

                                    // Divider
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: Container(
                                        width: 1,
                                        height: 16,
                                        color: Colors.grey[300],
                                      ),
                                    ),

                                    // TIME
                                    _buildInfoRow(
                                      Icons.access_time_outlined,
                                      "${jobData!['start_time']} - ${jobData!['end_time']}",
                                    ),
                                  ],
                                ),

                                // BENEFITS
                                if (jobData!['complimentary_benefits'] !=
                                        null &&
                                    (jobData!['complimentary_benefits'] as List)
                                        .isNotEmpty) ...[
                                  SizedBox(height: 12),
                                  _buildInfoRow(
                                    Icons.card_giftcard_outlined,
                                    (jobData!['complimentary_benefits'] as List)
                                        .join(', '),
                                  ),
                                ],

                                // ADDRESS (Always show if exists)
                                if (jobData!['business_detail']?['address'] !=
                                        null &&
                                    jobData!['business_detail']!['address']
                                        .toString()
                                        .trim()
                                        .isNotEmpty) ...[
                                  SizedBox(height: 12),
                                  _buildInfoRow(
                                    Icons.location_city_rounded,
                                    jobData!['business_detail']!['address'],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        bottom: BorderSide(
                          color: Colors.grey.shade200,
                          width: 1,
                        ),
                      ),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      labelColor: Colors.blue.shade800,
                      unselectedLabelColor: Colors.grey.shade600,
                      indicator: UnderlineTabIndicator(
                        borderSide: BorderSide(
                          width: 3,
                          color: Colors.blue.shade800,
                        ),
                        insets: EdgeInsets.symmetric(horizontal: 40),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                      tabs: [
                        Tab(
                          icon: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_outline, size: 18),
                              SizedBox(width: 8),
                              Text('Applied Jobs',),
                              SizedBox(width: 8),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Tab Content
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        // Applied Jobs Tab
                        AppliedJobsTab(
                          jobId: widget.jobId,
                          authToken: _authToken!,
                          baseUrl: baseUrl,
                          businessLatitude:
                              jobData!['business_detail']?['latitude']
                                  ?.toDouble(),
                          businessLongitude:
                              jobData!['business_detail']?['longitude']
                                  ?.toDouble(),
                          subscription:
                              jobData!['subscription_plan_name']?.toString(),
                        ),
                        // Driver List Tab
                        // DriverListPage(
                        //   jobId: widget.jobId,
                        //   authToken: _authToken!,
                        //   businessID:
                        //       jobData!['business_detail']?['id']?.toInt(),
                        //   businessLatitude:
                        //       jobData!['business_detail']?['latitude']
                        //           ?.toDouble(),
                        //   businessLongitude:
                        //       jobData!['business_detail']?['longitude']
                        //           ?.toDouble(),
                        //    subscription: jobData!['subscription_plan_name']?.toString(),
                        // ),
                      ],
                    ),
                  ),
                ],
              ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(fontSize: 14, color: Colors.black87),
          ),
        ),
      ],
    );
  }

  Widget _buildBusinessImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.trim().isEmpty || imageUrl == "null") {
      return Icon(Icons.store_mall_directory, size: 36, color: Colors.grey);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        "https://taskova.co.uk$imageUrl",
        height: 55,
        width: 75,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) {
          return Icon(Icons.store_mall_directory, size: 36, color: Colors.grey);
        },
      ),
    );
  }
}
