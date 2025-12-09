import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/view/Jobpost/instant_job_post.dart';
import 'package:jithin/view/Jobpost/schedulejob_post.dart';
import 'package:jithin/view/Specific_detailed/job_Postdetails.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';


class MyJobpostContent extends StatefulWidget {
  const MyJobpostContent({Key? key}) : super(key: key);

  @override
  State<MyJobpostContent> createState() => _MyJobpostContentState();
}

class _MyJobpostContentState extends State<MyJobpostContent> {
  final baseUrl = dotenv.env['BASE_URL'];
  String? _authToken;
  bool _isLoading = true;
  String? _errorMessage;

  // Business data
  List<dynamic>? _businessesList;
  Map<String, dynamic>? _businessData;

  // Job posts data
  List<dynamic>? _jobPosts;
  int applicantsCount = 0;

  // Selected business index
  final int _selectedBusinessIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadTokenAndFetchData();
  }

  @override
  void dispose() {
    // Cancel any ongoing operations or timers here if needed
    super.dispose();
  }

  // Safe setState - only call if widget is still mounted
  void _safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  Future<void> _loadTokenAndFetchData() async {
    try {
      await _loadToken();
      if (_authToken != null && mounted) {
        await fetchBusinesses();
      }
    } catch (e) {
      _safeSetState(() {
        _errorMessage = 'An error occurred: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _safeSetState(() {
        _authToken = prefs.getString('access_token');
      });

      if (_authToken == null) {
        _safeSetState(() {
          _errorMessage = 'Not logged in. Please login first.';
          _isLoading = false;
        });
      }
    } catch (e) {
      _safeSetState(() {
        _errorMessage = 'Failed to load authentication data: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Map<String, String> _getAuthHeaders() {
    return {
      'Authorization': 'Bearer $_authToken',
      'Content-Type': 'application/json',
    };
  }

  // Fetch businesses list API
  Future<void> fetchBusinesses() async {
    if (!mounted) return;

    _safeSetState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Fetch businesses list API
      final businessResponse = await http.get(
        Uri.parse(ApiConfig.businesses),
        headers: _getAuthHeaders(),
      );

      if (!mounted) return;

      if (businessResponse.statusCode == 200) {
        final List<dynamic> businessesList = json.decode(businessResponse.body);

        _safeSetState(() {
          _businessesList = businessesList;
        });

        if (businessesList.isEmpty) {
          _safeSetState(() {
            _errorMessage = 'No businesses found for this account';
            _isLoading = false;
          });
          return;
        }

        // Use the first business in the list by default
        _safeSetState(() {
          _businessData = businessesList[_selectedBusinessIndex];
        });

        // Fetch jobs for the selected business
        if (_businessData != null && _businessData!['id'] != null && mounted) {
          await fetchJobsForBusiness(_businessData!['id']);
        } else {
          _safeSetState(() {
            _isLoading = false;
          });
        }
      } else {
        _safeSetState(() {
          _errorMessage =
              'Failed to fetch businesses: ${businessResponse.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      _safeSetState(() {
        _errorMessage = 'Error occurred: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  //Application count with improved error handling
  Future<int> fetchApplicantsCount(int jobId) async {
    if (!mounted) return 0;

    try {
      final request = http.Request(
        'GET',
        Uri.parse('$baseUrl/api/job-requests/list/$jobId/'),
      );
      request.headers.addAll(_getAuthHeaders());

      final response = await request.send();

      if (!mounted) return 0;

      if (response.statusCode == 200) {
        final responseBody = await response.stream.bytesToString();
        final data = json.decode(responseBody);

        if (data is List) {
          return data.length;
        } else {
          print('Unexpected format: not a list for job $jobId');
        }
      } else if (response.statusCode == 404) {
        // Handle 404 gracefully - job might not have any applicants endpoint
        print('No applicants endpoint found for job $jobId (404)');
        return 0;
      } else {
        print(
          'Failed to fetch applicant count for job $jobId: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('Error fetching applicants for job $jobId: $e');
    }

    return 0;
  }

  //Get posts of specific business
  Future<void> fetchJobsForBusiness(int businessId) async {
    if (!mounted) return;

    _safeSetState(() {
      _isLoading = true;
      _errorMessage = null;
      _jobPosts = null;
    });

    try {
      final jobResponse = await http.get(
        Uri.parse('$baseUrl/api/job-posts/business/$businessId/'),
        headers: _getAuthHeaders(),
      );

      if (!mounted) return;

      if (jobResponse.statusCode == 200) {
        final jobData = json.decode(jobResponse.body);

        // Create a list to store futures for applicant counts
        final List<Future<void>> applicantFutures = [];

        // Create futures for fetching applicant counts
        for (var job in jobData) {
          if (mounted) {
            applicantFutures.add(
              fetchApplicantsCount(job['id'])
                  .then((count) {
                    if (mounted) {
                      job['applicants_count'] = count;
                    }
                  })
                  .catchError((error) {
                    print(
                      'Error fetching applicants for job ${job['id']}: $error',
                    );
                    if (mounted) {
                      job['applicants_count'] = 0;
                    }
                  }),
            );
          }
        }

        // Wait for all applicant count requests to complete
        if (mounted) {
          try {
            await Future.wait(applicantFutures);
          } catch (e) {
            print('Some applicant count requests failed: $e');
            // Continue anyway, some jobs will just show 0 applicants
          }
        }

        if (!mounted) return;

        // Sort jobs by created_at date in descending order (latest first)
        jobData.sort((a, b) {
          try {
            final dateA = DateTime.parse(a['created_at'] ?? '');
            final dateB = DateTime.parse(b['created_at'] ?? '');
            return dateB.compareTo(dateA); // Descending order (latest first)
          } catch (e) {
            return 0; // If parsing fails, keep original order
          }
        });

        _safeSetState(() {
          _jobPosts = jobData;
          _isLoading = false;
        });
      } else {
        _safeSetState(() {
          _errorMessage = 'Failed to fetch jobs: ${jobResponse.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      _safeSetState(() {
        _errorMessage = 'Error fetching jobs: $e';
        _isLoading = false;
      });
    }
  }

  void _showPostJobOptions(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder:
          (context) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.work_outline,
                          color: Colors.blue.shade700,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Choose Job Type",
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Select when you need the hire",
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Option 1: Hire for Today
                  _buildJobOption(
                    context: context,
                    icon: Icons.flash_on,
                    iconColor: Color(0xFF48BB78),
                    iconBgColor: Colors.green.shade50,
                    title: "Hire for Today",
                    subtitle: "Instant help for urgent tasks",
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const InstatJobPost(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // Option 2: Schedule for Later
                  _buildJobOption(
                    context: context,
                    icon: Icons.schedule,
                    iconColor: Colors.orange.shade600,
                    iconBgColor: Colors.orange.shade50,
                    title: "Schedule for Later",
                    subtitle: "Plan ahead and hire for a future date",
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ScheduleJobPost(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // Cancel button
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 12,
                        ),
                      ),
                      child: Text(
                        "Cancel",
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Widget _buildJobOption({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(12),
          color: Colors.grey.shade50,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 24),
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
                      color: Colors.grey.shade900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteJob(int jobId, String jobTitle) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/job-posts/$jobId/manual-delete/'),
        headers: _getAuthHeaders(),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 204) {
        // Success - refresh the job list
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.check_circle_outline,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Deleted!',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Job deleted successfully',
                        style: TextStyle(fontSize: 13, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            backgroundColor: const Color.fromARGB(
              255,
              185,
              50,
              16,
            ), // Modern green
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            duration: const Duration(seconds: 3),
            elevation: 6,
          ),
        );

        // Refresh jobs list
        if (_businessData != null && _businessData!['id'] != null && mounted) {
          await fetchJobsForBusiness(_businessData!['id']);
        }
      } else {
        throw Exception('Failed to delete job: ${response.statusCode}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting job: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showDeleteConfirmation(int jobId, String jobTitle) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          elevation: 0,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFDDDDDD), width: 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with icon
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF3F3),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFE0E0),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFD32F2F),
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Text(
                          'Delete Job Post',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Content
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Are you sure you want to delete this job post?',
                        style: TextStyle(
                          fontSize: 15,
                          color: Color(0xFF212529),
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: Color(0xFF6C757D),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'This action cannot be undone.',
                              style: TextStyle(
                                fontSize: 13,
                                color: const Color(0xFF6C757D).withOpacity(0.9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Actions
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(4),
                      bottomRight: Radius.circular(4),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Cancel Button
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF495057),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                            side: const BorderSide(color: Color(0xFFCED4DA)),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Delete Button
                      ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _deleteJob(jobId, jobTitle);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD32F2F),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.delete_outline, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Delete',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],

      body: Column(
        children: [
          // Add a refresh button at the top
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 60, color: Colors.red[400]),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loadTokenAndFetchData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[700],
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  'Try Again',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTokenAndFetchData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 16.0),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildJobsSection(),
            SizedBox(height: 50),
            _buildJobsList(),
          ],
        ),
      ),
    );
  }

  Widget _buildJobsSection() {
    return Padding(
      padding: const EdgeInsets.all(10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.work_outline,
                      color: Colors.blue[700],
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Job Postings',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey[900],
                        ),
                      ),
                      Text(
                        'Active listings',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (_businessData != null)
                TextButton(
                  onPressed: () => _showPostJobOptions(context),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color.fromARGB(255, 3, 106, 191),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    backgroundColor: const Color.fromARGB(
                      255,
                      3,
                      106,
                      191,
                    ).withOpacity(0.08),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(
                            255,
                            3,
                            106,
                            191,
                          ).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.add, size: 16),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'New Job',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildJobsList() {
    if (_jobPosts == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_jobPosts!.isEmpty) {
      return Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon container
            Lottie.asset(
              'assets/socialv no data.json',
              width: 200,
              height: 200,
            ),

            const SizedBox(height: 24),

            // Title
            Text(
              'No Job Postings Yet',
              style: GoogleFonts.roboto(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F2937),
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _jobPosts!.length,
      itemBuilder:
          (context, index) => Column(
            children: [
              _buildJobCard(_jobPosts![index]),
              const SizedBox(height: 16),
            ],
          ),
    );
  }

  Widget _buildJobCard(Map<String, dynamic> job) {
    final String jobTitle = job['title'] ?? 'Untitled Position';
    final String jobType = job['description'] ?? 'Not specified';
    final List<dynamic> benefitsList = job['complimentary_benefits'] ?? [];
    final List<String> benefits =
        benefitsList
            .map((item) => item.toString())
            .toList(); // Format creation date
    String postedDate = 'Unknown date';
    if (job['created_at'] != null) {
      try {
        final DateTime dateTime = DateTime.parse(job['created_at']);
        final now = DateTime.now();
        final difference = now.difference(dateTime);

        if (difference.inDays == 0) {
          postedDate = 'Today';
        } else if (difference.inDays == 1) {
          postedDate = 'Yesterday';
        } else if (difference.inDays < 7) {
          postedDate = '${difference.inDays} days ago';
        } else {
          postedDate = DateFormat('MMM d, yyyy').format(dateTime);
        }
      } catch (e) {
        postedDate = 'Invalid date';
      }
    }

    String jobDateFormatted = 'Not set';
    if (job['job_date'] != null) {
      try {
        final jobDate = DateTime.parse(job['job_date']);
        jobDateFormatted = DateFormat('MMM d, yyyy').format(jobDate);
      } catch (e) {
        jobDateFormatted = 'Invalid date';
      }
    }

    // Status logic
    Color statusColor = Colors.green;
    String statusText = 'Active';

    if (job['status'] != null) {
      switch (job['status'].toString().toLowerCase()) {
        case 'active':
          statusColor = Colors.green;
          statusText = 'Active';
          break;
        case 'closed':
          statusColor = Colors.red;
          statusText = 'Closed';
          break;
        case 'draft':
          statusColor = Colors.orange;
          statusText = 'Draft';
          break;
        case 'pending':
          statusColor = Colors.blue;
          statusText = 'Pending';
          break;
        case 'inactive':
          statusColor = Colors.grey;
          statusText = 'Inactive';
          break;
        default:
          statusColor = Colors.grey;
          statusText = job['status'].toString();
      }
    } else {
      // Fallback to is_active field if status is null
      if (job['is_active'] == true) {
        statusColor = Colors.green;
        statusText = 'Active';
      } else {
        statusColor = Colors.red;
        statusText = 'Inactive';
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[100]!, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color.fromARGB(255, 197, 196, 196),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: const Color.fromARGB(255, 146, 197, 240),
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            
            // Header with status indicator
            // Add this after the status container in the header section
if (job['is_scheduled'] == true) ...[
  // const SizedBox(height: 8),
  Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.orange.shade50,
      borderRadius: BorderRadius.circular(12),
      // border: Border.all(
      //   color: Colors.orange.shade300,
      //   width: 1.5,
      // ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.schedule,
          size: 14,
          color: Colors.orange.shade700,
        ),
        const SizedBox(width: 6),
        Text(
          'Scheduled Post',
          style: TextStyle(
            color: Colors.orange.shade700,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ],
    ),
  ),
],
            Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(11),
                  topRight: Radius.circular(11),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: const Color.fromARGB(255, 209, 209, 209),
                    width: 1,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Job ID: #${job['id'] ?? 'N/A'}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                      fontSize: 14,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: statusColor.withOpacity(0.3),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          statusText,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Job details
            Container(
              color: const Color.fromARGB(255, 255, 255, 255),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                jobTitle,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade900,
                                  letterSpacing: -0.5,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 16,
                                runSpacing: 10,
                                children: [
                                  _buildJobTag(
                                    Icons.work_outline,
                                    jobType,
                                    iconColor: Colors.grey.shade600,
                                  ),
                                  _buildJobTag(
                                    Icons.calendar_today_outlined,
                                    'Posted: $postedDate',
                                    iconColor: Colors.grey.shade600,
                                  ),
                                  _buildJobTag(
                                    Icons.event_outlined,
                                    'Job Date: $jobDateFormatted',
                                    iconColor: Colors.grey.shade600,
                                  ),
                                ],
                              ),
                              if (benefits.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Benefits:',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children:
                                          benefits.map((benefit) {
                                            return Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.blue.shade50,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                  color: Colors.blue.shade100,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.check_circle,
                                                    size: 14,
                                                    color: Colors.blue.shade700,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    benefit,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          Colors.blue.shade800,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }).toList(),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${job['applicants_count'] ?? 0} Applicants',
                              style: const TextStyle(
                                color: Color.fromARGB(255, 29, 186, 1),
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // Actions
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: Colors.red.shade600,
                            ),
                            label: Text(
                              'Delete',
                              style: TextStyle(
                                color: Colors.red.shade600,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                letterSpacing: -0.2,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(
                                color: Colors.red.shade300,
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              _showDeleteConfirmation(job['id'], jobTitle);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(
                              Icons.people_outline,
                              size: 18,
                              color: Colors.white,
                            ),
                            label: const FittedBox(
                              fit: BoxFit.none,
                              child: Text(
                                'Applications',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14, // always stays 14
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),

                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color.fromARGB(
                                255,
                                3,
                                106,
                                191,
                              ),
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) =>
                                          JobPostDetailsPage(jobId: job['id']),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobTag(
    IconData icon,
    String text, {
    Color iconColor = Colors.grey,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }
}
