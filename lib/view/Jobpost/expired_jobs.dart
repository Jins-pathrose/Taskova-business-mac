import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/Model/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ExpiredJobsContent extends StatefulWidget {
  const ExpiredJobsContent({Key? key}) : super(key: key);

  @override
  State<ExpiredJobsContent> createState() => _ExpiredJobsContentState();
}

class _ExpiredJobsContentState extends State<ExpiredJobsContent> {
  List<dynamic> _expiredJobsList = [];
  bool _isLoadingExpiredJobs = false;
  String? _errorMessage;
  String? _authToken;
  Map<int, bool> _jobRatingStatus = {};
  Map<int, bool> _isSubmittingRating = {};
  String _activeTab = 'all';
  List<dynamic> _filteredJobPosts = [];
  List<dynamic>? _jobPosts;


  @override
  void initState() {
    super.initState();
    loadTokenAndFetchExpiredJobs();
  }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _authToken = prefs.getString('access_token');
    });
  }

  Map<String, String> _getAuthHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_authToken',
    };
  }

  Future<bool> checkRatingExists(int jobId) async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/ratings/?rater_type=business&ratee_type=user&job_post=$jobId'),
        headers: _getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final List<dynamic> ratings = json.decode(response.body);
        return ratings.isNotEmpty;
      }
      return false;
    } catch (e) {
      print('Error checking rating: $e');
      return false;
    }
  }

  Future<bool> submitRating(int jobId, int driverId, int rating, String comment) async {
    try {
      setState(() {
        _isSubmittingRating[jobId] = true;
      });

      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/ratings/'),
        headers: _getAuthHeaders(),
        body: json.encode({
          'job': jobId,
          'ratee': driverId,
          'rating': rating,
          'comment': comment,
          'rater_type': 'business',
          'ratee_type': 'user',
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          _jobRatingStatus[jobId] = true;
          _isSubmittingRating[jobId] = false;
        });
        return true;
      } else {
        setState(() {
          _isSubmittingRating[jobId] = false;
        });
        return false;
      }
    } catch (e) {
      setState(() {
        _isSubmittingRating[jobId] = false;
      });
      print('Error submitting rating: $e');
      return false;
    }
  }

  void showRatingDialog(BuildContext context, dynamic job) {
    int selectedRating = 5;
    TextEditingController commentController = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 0,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 400),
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
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.star_rounded,
                            color: Colors.amber.shade700,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Rate Driver',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1F2937),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                job['hired_driver']['username'] ?? 'Driver',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    
                    // Star Rating
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (index) {
                            return GestureDetector(
                              onTap: () {
                                setDialogState(() {
                                  selectedRating = index + 1;
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Icon(
                                  index < selectedRating 
                                      ? Icons.star_rounded 
                                      : Icons.star_outline_rounded,
                                  color: index < selectedRating 
                                      ? Colors.amber.shade600 
                                      : Colors.grey.shade400,
                                  size: 36,
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        selectedRating == 5 ? 'Excellent!' :
                        selectedRating == 4 ? 'Very Good' :
                        selectedRating == 3 ? 'Good' :
                        selectedRating == 2 ? 'Fair' : 'Poor',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Comment Field
                    TextField(
                      controller: commentController,
                      decoration: InputDecoration(
                        labelText: 'Your Feedback (Optional)',
                        hintText: 'Share your experience...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF036ABF),
                            width: 2,
                          ),
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.all(16),
                      ),
                      maxLines: 3,
                      maxLength: 200,
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                            child: Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: _isSubmittingRating[job['id']] == true
                                ? null
                                : () async {
                                    final success = await submitRating(
                                      job['id'],
                                      job['hired_driver']['id'],
                                      selectedRating,
                                      commentController.text,
                                    );
                                    
                                    Navigator.pop(context);
                                    
                                    if (success) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: const Row(
                                            children: [
                                              Icon(Icons.check_circle, color: Colors.white),
                                              SizedBox(width: 12),
                                              Text('Rating submitted successfully'),
                                            ],
                                          ),
                                          backgroundColor: Colors.green.shade600,
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: const Row(
                                            children: [
                                              Icon(Icons.error, color: Colors.white),
                                              SizedBox(width: 12),
                                              Text('Failed to submit rating'),
                                            ],
                                          ),
                                          backgroundColor: Colors.red.shade600,
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF036ABF),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: _isSubmittingRating[job['id']] == true
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'Submit Rating',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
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
    );
  }

  Future<void> fetchExpiredJobs() async {
    setState(() {
      _isLoadingExpiredJobs = true;
      _errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/jobs/archived/'),
        headers: _getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final List<dynamic> expiredJobs = json.decode(response.body);

        for (var job in expiredJobs) {
          if (job['hired_driver'] != null) {
            final hasRating = await checkRatingExists(job['id']);
            _jobRatingStatus[job['id']] = hasRating;
          }
        }

        setState(() {
          _expiredJobsList = expiredJobs;
          _isLoadingExpiredJobs = false;
        });
        print('Fetched ${expiredJobs.length} expired jobs');
      } else {
        setState(() {
          _errorMessage = 'Failed to fetch expired jobs: ${response.statusCode}';
          _isLoadingExpiredJobs = false;
        });
        print('Error: ${response.reasonPhrase}');
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error fetching expired jobs: ${e.toString()}';
        _isLoadingExpiredJobs = false;
      });
      print('Exception: $e');
    }
  }

  Future<void> loadTokenAndFetchExpiredJobs() async {
    try {
      await _loadToken();
      if (_authToken != null) {
        await fetchExpiredJobs();
      } else {
        setState(() {
          _errorMessage = 'No authentication token found. Please login again.';
          _isLoadingExpiredJobs = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'An error occurred: ${e.toString()}';
        _isLoadingExpiredJobs = false;
      });
    }
  }

  Widget _buildInfoRow(IconData icon, String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: valueColor ?? const Color(0xFF1F2937),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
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
  Widget buildExpiredJobsList() {
    if (_isLoadingExpiredJobs) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF036ABF)),
            ),
            const SizedBox(height: 16),
            Text(
              'Loading expired jobs...',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: Colors.red.shade400,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Oops! Something went wrong',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Please check your internet connection and try again.',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: loadTokenAndFetchExpiredJobs,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF036ABF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_expiredJobsList.isEmpty) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.work_off_outlined,
                  size: 48,
                  color: Colors.grey.shade400,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'No Expired Jobs',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your completed jobs will appear here',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: fetchExpiredJobs,
      color: const Color(0xFF036ABF),
      child: ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: _expiredJobsList.length,
        itemBuilder: (context, index) {
          final job = _expiredJobsList[index];
          final hasHiredDriver = job['hired_driver'] != null;
          final isAlreadyRated = _jobRatingStatus[job['id']] ?? false;
          
          return Container(
            margin: const EdgeInsets.only(bottom: 16),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with title and status
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              job['title'] ?? 'No Title',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              job['description'] ?? 'No Description',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.red.shade200,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule,
                              size: 14,
                              color: Colors.red.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Expired',
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Job details
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _buildInfoRow(
                        Icons.calendar_today,
                        'Date',
                        job['job_date'] ?? 'N/A',
                      ),
                      _buildInfoRow(
                        Icons.money,
                        'Rate',
                        '£${job['hourly_rate'] ?? '0'}/hr',
                        valueColor: Colors.green.shade700,
                      ),
                      if (job['business_detail'] != null)
                        _buildInfoRow(
                          Icons.business,
                          'Business',
                          job['business_detail']['name'] ?? 'N/A',
                        ),
                      if (hasHiredDriver)
                        _buildInfoRow(
                          Icons.person,
                          'Driver',
                          job['hired_driver']['username'] ?? 'N/A',
                          valueColor: const Color(0xFF036ABF),
                        ),
                    ],
                  ),
                ),
                
                // Driver status and action
                if (hasHiredDriver || !hasHiredDriver)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(12),
                        bottomRight: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (!hasHiredDriver) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.person_off,
                                  size: 16,
                                  color: Colors.grey.shade600,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'No Driver Hired',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (isAlreadyRated) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.green.shade200,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  size: 16,
                                  color: Colors.green.shade700,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Driver Rated',
                                  style: TextStyle(
                                    color: Colors.green.shade700,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => showRatingDialog(context, job),
                              icon: const Icon(Icons.star_rounded, size: 18),
                              label: const Text('Rate Driver'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.amber.shade600,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: buildExpiredJobsList(),
    );
  }
}