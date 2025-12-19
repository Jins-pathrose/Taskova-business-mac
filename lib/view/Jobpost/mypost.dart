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

  String _activeTab = 'all';
  List<dynamic> _filteredJobPosts = [];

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
      print(businessId);
      print('111111111111111111111111111111111');
      if (!mounted) return;

      if (jobResponse.statusCode == 200) {
        final jobData = json.decode(jobResponse.body);
        print(jobData);
        print('55555555555555555555555555555555');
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
          _filteredJobPosts = jobData; // Initialize filtered list with all jobs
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
                'Please check your internet connection and try again.',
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
            // _buildJobsSection(),
            _buildJobTypeTabs(context),
            SizedBox(height: 16),
            _buildJobsList(),
          ],
        ),
      ),
    );
  }

  Widget _buildJobTypeTabs(BuildContext context) {
    final totalJobs = _jobPosts?.length ?? 0;
    final instantJobs =
        _jobPosts?.where((job) => job['is_scheduled'] == false).length ?? 0;
    final scheduledJobs =
        _jobPosts?.where((job) => job['is_scheduled'] == true).length ?? 0;

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildMaterialTab(
            context: context,
            label: 'All Jobs',
            count: totalJobs,
            isActive: _activeTab == 'all',
            onTap: () {
              setState(() {
                _activeTab = 'all';
                _filteredJobPosts = _jobPosts ?? [];
              });
            },
          ),
          _buildMaterialTab(
            context: context,
            label: 'Instant',
            count: instantJobs,
            isActive: _activeTab == 'instant',
            onTap: _filterInstantJobs,
          ),
          _buildMaterialTab(
            context: context,
            label: ' Scheduled',
            count: scheduledJobs,
            isActive: _activeTab == 'scheduled',
            onTap: _filterScheduledJobs,
          ),
        ],
      ),
    );
  }

  void _filterInstantJobs() {
    setState(() {
      _activeTab = 'instant';
      _filteredJobPosts =
          _jobPosts?.where((job) => job['is_scheduled'] == false).toList() ??
          [];
    });
  }

  void _filterScheduledJobs() {
    setState(() {
      _activeTab = 'scheduled';
      _filteredJobPosts =
          _jobPosts?.where((job) => job['is_scheduled'] == true).toList() ?? [];
    });
  }

  Widget _buildMaterialTab({
    required BuildContext context,
    required String label,
    required int count,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(100),
        onTap: onTap,
        child: Container(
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isActive ? Colors.white : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: isActive ? Colors.white : Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      count.toString(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color:
                            isActive
                                ? theme.colorScheme.primary
                                : Colors.grey.shade700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildJobsList() {
    // Use _filteredJobPosts instead of _jobPosts
    final displayJobs = _filteredJobPosts;

    if (_jobPosts == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (displayJobs.isEmpty) {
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

            // Dynamic title based on active tab
            Text(
              _getEmptyStateTitle(),
              style: GoogleFonts.roboto(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F2937),
                letterSpacing: -0.5,
              ),
            ),

            const SizedBox(height: 8),

            // Dynamic subtitle based on active tab
            Text(
              _getEmptyStateSubtitle(),
              textAlign: TextAlign.center,
              style: GoogleFonts.roboto(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: displayJobs.length,
      itemBuilder:
          (context, index) =>
              Column(children: [_buildJobCard(displayJobs[index])]),
    );
  }

  // Helper methods for empty state messages
  String _getEmptyStateTitle() {
    switch (_activeTab) {
      case 'instant':
        return 'No Instant Jobs';
      case 'scheduled':
        return 'No Scheduled Jobs';
      default:
        return 'No Job Postings Yet';
    }
  }

  String _getEmptyStateSubtitle() {
    switch (_activeTab) {
      case 'instant':
        return 'You haven\'t posted any instant jobs yet';
      case 'scheduled':
        return 'You haven\'t scheduled any jobs for later';
      default:
        return 'Create your first job posting to get started';
    }
  }

  Widget _buildJobCard(Map<String, dynamic> job) {
    final String jobTitle = job['title'] ?? 'Untitled Position';
    final String location =
        job['business_detail']?['address'] ?? 'Location not specified';
    final String businessName = job['business_detail']?['name'] ?? '';

    // Format job date
    String jobDateFormatted = 'Not set';
    if (job['job_date'] != null) {
      try {
        final jobDate = DateTime.parse(job['job_date']);
        jobDateFormatted = DateFormat('d MMMM').format(jobDate);
      } catch (e) {
        jobDateFormatted = 'Invalid date';
      }
    }

    // Format time from HH:MM:SS to HH:MM AM/PM
    String timeFormatted = 'Time not set';
    if (job['start_time'] != null && job['end_time'] != null) {
      try {
        final startTime = job['start_time'].toString();
        final endTime = job['end_time'].toString();

        // Parse time strings (format: HH:MM:SS)
        final startParts = startTime.split(':');
        final endParts = endTime.split(':');

        if (startParts.length >= 2 && endParts.length >= 2) {
          int startHour = int.parse(startParts[0]);
          int startMinute = int.parse(startParts[1]);
          int endHour = int.parse(endParts[0]);
          int endMinute = int.parse(endParts[1]);

          // Format to 12-hour format with AM/PM
          String formatTime(int hour, int minute) {
            final period = hour >= 12 ? 'pm' : 'am';
            final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
            final displayMinute = minute.toString().padLeft(2, '0');
            return '$displayHour:$displayMinute $period';
          }

          timeFormatted = '${formatTime(startHour, startMinute)}';
        }
      } catch (e) {
        timeFormatted = '${job['start_time']} - ${job['end_time']}';
      }
    }
    // Get image URL from business_detail
    String imageUrl = '';
    if (job['business_detail'] != null &&
        job['business_detail']['image'] != null) {
      String imagePath = job['business_detail']['image'];
      print(imagePath);
      print(0000000000000000000000000000000000000);
      // Construct full URL - adjust base URL as needed for your API
      if (imagePath.isNotEmpty) {
        // If it's already a full URL, use it as is
        if (imagePath.startsWith('http')) {
          imageUrl = imagePath;
        } else {
          // Otherwise, prepend your API base URL
          imageUrl = 'https://taskova.co.uk$imagePath';
        }
      }
      print(imageUrl);
      print('9999999999999999999999999999999999999999999999999');
    }

    return Dismissible(
      key: Key(job['id'].toString()),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        // Show premium confirmation dialog
        return await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 0,
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Icon
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.delete_outline,
                        color: Colors.red[600],
                        size: 35,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Title
                    const Text(
                      'Delete Job Post',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Content
                    Text(
                      'Are you sure you want to delete "$jobTitle"?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: Colors.grey[700],
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),

                    Text(
                      'This action cannot be undone.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[500],
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Buttons
                    Row(
                      children: [
                        // Cancel button
                        Expanded(
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey[300]!,
                                width: 1,
                              ),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(false),
                                borderRadius: BorderRadius.circular(12),
                                child: const Center(
                                  child: Text(
                                    'Cancel',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Delete button
                        Expanded(
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Colors.red[600]!, Colors.red[700]!],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.red.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(true),
                                borderRadius: BorderRadius.circular(12),
                                child: const Center(
                                  child: Text(
                                    'Delete',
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
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      onDismissed: (direction) {
        // Handle deletion
        _deleteJob(job['id'], job['title']);
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline, color: Colors.white, size: 30),
            SizedBox(height: 4),
            Text(
              'Delete',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => JobPostDetailsPage(jobId: job['id']),
            ),
          );
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left side - Image
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.25,
                      height: MediaQuery.of(context).size.width * 0.25 * 0.7,
                      color: Colors.grey[100],
                      child:
                          imageUrl.isNotEmpty
                              ? Image.network(
                                imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return _buildPlaceholderImage(jobTitle);
                                },
                              )
                              : _buildPlaceholderImage(jobTitle),
                    ),
                  ),
                ),

                // Right section - Job details
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Job title
                        Text(
                          jobTitle,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue[700],
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),

                        // Location with business name
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.near_me_rounded,
                              size: 16,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                businessName.isNotEmpty
                                    ? '$businessName, $location'
                                    : location,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[700],
                                  height: 1.3,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Date and time row
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            // Date
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  size: 14,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  jobDateFormatted,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[700],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.access_time,
                                  size: 14,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  timeFormatted,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[700],
                                  ),
                                ),
                              ],
                            ),
                            // Time
                            // Row(
                            //   mainAxisSize: MainAxisSize.min,
                            //   children: [
                            //     Icon(
                            //       Icons.access_time,
                            //       size: 14,
                            //       color: Colors.grey[600],
                            //     ),
                            //     const SizedBox(width: 4),
                            //     Flexible(
                            //       child: Text(
                            //         timeFormatted,
                            //         style: TextStyle(
                            //           fontSize: 12,
                            //           color: Colors.grey[700],
                            //         ),
                            //         overflow: TextOverflow.ellipsis,
                            //       ),
                            //     ),
                            //   ],
                            // ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper widget for placeholder image
  Widget _buildPlaceholderImage(String jobTitle) {
    return Container(
      color: Colors.blue[50],
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.work_outline, size: 40, color: Colors.blue[300]),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                jobTitle.split(' ').take(2).join('\n'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.blue[700],
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
