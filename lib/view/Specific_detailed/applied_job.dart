import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/view/Specific_detailed/hired_driver.dart';
import 'package:jithin/view/chat.dart';


class AppliedJobsTab extends StatefulWidget {
  final int jobId;
  final String authToken;
  final String baseUrl;
  final double? businessLatitude;
  final double? businessLongitude;
  final String? subscription;

  const AppliedJobsTab({
    super.key,
    required this.jobId,
    required this.authToken,
    required this.baseUrl,
    this.businessLatitude,
    this.businessLongitude,
    this.subscription,
  });

  @override
  State<AppliedJobsTab> createState() => _AppliedJobsTabState();
}

class _AppliedJobsTabState extends State<AppliedJobsTab> {
  bool _isLoading = true;
  List<dynamic> jobRequests = [];
  List<dynamic> filteredJobRequests = [];
  Map<int, String> jobOTPs = {};
  // Filter variables
  String _selectedFilter = 'All';
  double _maxDistance = 30;
  double _minRating = 0.0;
  bool _isFilterVisible = false;

  @override
  void initState() {
    super.initState();
    fetchJobRequests();
    fetchJobRequests().then((_) {
      // After fetching job requests, get OTPs for all accepted jobs
      for (var req in jobRequests) {
        if (req['status'] == 'accepted') {
          _fetchOTP(req['job_request_id']);
        }
      }
    });
  }

  Map<String, String> _getAuthHeaders() {
    return {
      'Authorization': 'Bearer ${widget.authToken}',
      'Content-Type': 'application/json',
    };
  }

  Future<void> fetchJobRequests() async {
    print('Fetching job requests for job ID: ${widget.jobId}');
    try {
      var request = http.Request(
        'GET',
        Uri.parse('${widget.baseUrl}/api/job-requests/list/${widget.jobId}'),
      );
      request.headers.addAll({'Authorization': 'Bearer ${widget.authToken}'});

      http.StreamedResponse response = await request.send();

      if (response.statusCode == 200) {
        String responseBody = await response.stream.bytesToString();
        final List<dynamic> requestData = json.decode(responseBody);
        setState(() {
          jobRequests = requestData;
          _applyFilters();
        });
      } else {
        print("Job Requests Error: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Job Requests Exception: $e");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 3959;
    double dLat = _degreesToRadians(lat2 - lat1);
    double dLon = _degreesToRadians(lon2 - lon1);
    double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(lat1)) *
            cos(_degreesToRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * (pi / 180);
  }

  double? _getDriverDistance(Map<String, dynamic> request) {
    if (widget.businessLatitude == null ||
        widget.businessLongitude == null ||
        request['latitude'] == null ||
        request['longitude'] == null) {
      return null;
    }
    return _calculateDistance(
      widget.businessLatitude!,
      widget.businessLongitude!,
      request['latitude'].toDouble(),
      request['longitude'].toDouble(),
    );
  }

  void _applyFilters() {
    List<dynamic> filtered = List.from(jobRequests);

    if (_selectedFilter == 'Accepted') {
      filtered = filtered.where((req) => req['status'] == 'accepted').toList();
    } else if (_selectedFilter == 'Pending') {
      filtered = filtered.where((req) => req['status'] == 'pending').toList();
    }

    filtered =
        filtered.where((req) {
          double? distance = _getDriverDistance(req);
          return distance == null || distance <= _maxDistance;
        }).toList();

    filtered =
        filtered.where((req) {
          double rating = (req['average_rating'] ?? 0.0).toDouble();
          return rating >= _minRating;
        }).toList();

    filtered.sort((a, b) {
      double? distanceA = _getDriverDistance(a);
      double? distanceB = _getDriverDistance(b);
      if (distanceA == null && distanceB == null) return 0;
      if (distanceA == null) return 1;
      if (distanceB == null) return -1;
      return distanceA.compareTo(distanceB);
    });

    setState(() {
      filteredJobRequests = filtered;
    });
  }

  Future<void> _hireDriver(int jobRequestId) async {
    print('Hire Request ID: $jobRequestId');
    final url = Uri.parse(
      '${widget.baseUrl}/api/job-requests/$jobRequestId/accept/',
    );
    try {
      final response = await http.post(
        url,
        headers: _getAuthHeaders(),
        body: json.encode({}),
      );
      if (response.statusCode == 200) {
        // After successful hire, fetch the OTP
        await _fetchOTP(jobRequestId);
        await fetchJobRequests();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Driver hired successfully!')));
      }
    } catch (e) {
      print('Hire Error: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to hire driver: $e')));
    }
  }

  Future<void> _fetchOTP(int jobRequestId) async {
    print('Fetching OTP for job request $jobRequestId');
    final url = Uri.parse(
      '${widget.baseUrl}/api/job-requests/$jobRequestId/accept/',
    );
    try {
      final response = await http.get(url, headers: _getAuthHeaders());
      print('OTP Response: ${response.statusCode} - ${response.body}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('OTP Data: $data');
        setState(() {
          jobOTPs[jobRequestId] = data['otp'].toString();
        });
      } else {
        print('OTP Fetch Error: ${response.reasonPhrase}');
      }
    } catch (e) {
      print('OTP Fetch Exception: $e');
    }
  }

  Future<void> _cancelJobRequest(int jobRequestId) async {
    final url = Uri.parse(
      '${widget.baseUrl}/api/job-request/$jobRequestId/cancel-by-shopkeeper/',
    );
    try {
      final response = await http.post(
        url,
        headers: _getAuthHeaders(),
        body: json.encode({}),
      );
      if (response.statusCode == 200) {
        await fetchJobRequests();
      } else {
        print('Cancel Error: ${response.reasonPhrase}');
      }
    } catch (e) {
      print('Cancel Exception: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (_isFilterVisible) {
          setState(() {
            _isFilterVisible = false;
          });
          return false; // prevent popping the page
        }
        return true; // allow default back navigation
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        // floatingActionButton: FloatingActionButton(
        //   onPressed: () {
        //     setState(() {
        //       _isFilterVisible = !_isFilterVisible;
        //     });
        //   },
        //   child: Icon(
        //     _isFilterVisible ? Icons.filter_alt_off : Icons.filter_alt,
        //   ),
        // ),
        body:
            _isLoading
                ? Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Filter Section
                      if (_isFilterVisible)
                        Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Filters',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 12),
                                Row(
                                  children: [
                                    Text('Status: '),
                                    DropdownButton<String>(
                                      value: _selectedFilter,
                                      items:
                                          ['All', 'Accepted', 'Pending'].map((
                                            String value,
                                          ) {
                                            return DropdownMenuItem<String>(
                                              value: value,
                                              child: Text(value),
                                            );
                                          }).toList(),
                                      onChanged: (String? newValue) {
                                        setState(() {
                                          _selectedFilter = newValue!;
                                          _applyFilters();
                                        });
                                      },
                                    ),
                                  ],
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Max Distance: ${_maxDistance.toInt()} miles',
                                ),
                                Slider(
                                  value: _maxDistance,
                                  min: 1,
                                  max: 30,
                                  divisions: 29,
                                  onChanged: (double value) {
                                    setState(() {
                                      _maxDistance = value;
                                      _applyFilters();
                                    });
                                  },
                                ),
                                Text(
                                  'Min Rating: ${_minRating.toStringAsFixed(1)}',
                                ),
                                Slider(
                                  value: _minRating,
                                  min: 0,
                                  max: 5,
                                  divisions: 50,
                                  onChanged: (double value) {
                                    setState(() {
                                      _minRating = value;
                                      _applyFilters();
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Applied Drivers Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Applied Drivers',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${filteredJobRequests.length}/${jobRequests.length}',
                          ),
                        ],
                      ),
                      SizedBox(height: 16),

                      // Drivers List
                      if (filteredJobRequests.isEmpty)
                        Padding(
                          padding: EdgeInsets.all(48),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.blue[50]!,
                                        Colors.blue[100]!,
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.blue.withOpacity(0.15),
                                        blurRadius: 20,
                                        offset: Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.search_off_rounded,
                                    size: 48,
                                    color: Colors.blue[600],
                                  ),
                                ),
                                SizedBox(height: 24),
                                Text(
                                  'No drivers found',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'No drivers match your current criteria.\nCheck back later.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...filteredJobRequests.map((req) {
                          final bool isAccepted = req['status'] == 'accepted';
                          final bool isCompleted = req['status'] == 'completed';
                          final bool isCancelled =
                              req['status'] == 'cancelled_by_shopkeeper' ||
                              req['status'] == 'cancelled_by_driver';
                          final int jobRequestId = req['job_request_id'];
                          final int driverId = req['driver_id'];
                          final bool hasChatRoom = req['chat_room_id'] != null;

                          final String driverName =
                              req['driver_name'] ?? 'Unknown Driver';
                          final double averageRating =
                              (req['average_rating'] ?? 0.0).toDouble();
                          final String preferredAddress =
                              req['preferred_working_address'] ??
                              'Address not provided';
                          final double? distance = _getDriverDistance(req);

                          return Card(
  color: Colors.white,
  margin: EdgeInsets.only(bottom: 12),
  elevation: 2,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  ),
  child: Padding(
    padding: EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // TOP ROW: Driver Info & Status
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile Picture
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.grey.shade200,
                  width: 2,
                ),
              ),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: Colors.grey.shade100,
                backgroundImage: req['profile_picture'] != null
                    ? NetworkImage('${widget.baseUrl}${req['profile_picture']}')
                    : null,
                child: req['profile_picture'] == null
                    ? Icon(
                        Icons.person_outline,
                        size: 22,
                        color: Colors.grey.shade500,
                      )
                    : null,
              ),
            ),
            SizedBox(width: 12),
            
            // Driver Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        driverName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      // Status Badge
                      if (isAccepted)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.green.shade600, Colors.green.shade800],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'HIRED',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        )
                      else if (isCancelled)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade100,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.red.shade300,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            req['status'] == 'cancelled_by_shopkeeper'
                                ? 'CANCELLED'
                                : 'DRIVER CANCELLED',
                            style: TextStyle(
                              color: Colors.red.shade800,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    'ID: $driverId',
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
        
        SizedBox(height: 12),
        
        // MIDDLE ROW: Driver Stats
        Container(
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Rating
              Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: Colors.amber.shade600,
                      ),
                      SizedBox(width: 4),
                      Text(
                        averageRating > 0 ? averageRating.toStringAsFixed(1) : '--',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade900,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Rating',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              
              // Distance
              if (distance != null)
                Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: Colors.blue.shade600,
                        ),
                        SizedBox(width: 4),
                        Text(
                          '${distance.toStringAsFixed(1)} mi',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade900,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Distance',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              
              // Experience
              Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.work_outline,
                        size: 16,
                        color: Colors.purple.shade600,
                      ),
                      SizedBox(width: 4),
                      Text(
                        req['driving_duration']?.split(' ').first ?? '--',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade900,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Experience',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              
              // Disability Status
              Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: req['has_disability'] == true
                          ? Colors.blue.shade50
                          : Colors.green.shade50,
                    ),
                    child: Icon(
                      req['has_disability'] == true
                          ? Icons.accessible_forward
                          : Icons.accessibility_new,
                      size: 18,
                      color: req['has_disability'] == true
                          ? Colors.blue.shade700
                          : Colors.green.shade700,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    req['has_disability'] ? 'Yes' : 'No',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        
        // OTP SECTION
        if (isAccepted && jobOTPs.containsKey(jobRequestId))
          Container(
            margin: EdgeInsets.only(top: 12),
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.orange.shade50,
                  Colors.amber.shade50,
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.orange.shade200,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade600,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VERIFICATION CODE',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.orange.shade700,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          jobOTPs[jobRequestId]!,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.orange.shade900,
                            letterSpacing: 3,
                          ),
                        ),
                        SizedBox(width: 12),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(text: jobOTPs[jobRequestId]!),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('OTP copied to clipboard'),
                                backgroundColor: Colors.orange.shade600,
                              ),
                            );
                          },
                          child: Container(
                            padding: EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.copy,
                              size: 16,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        
        // ACTION BUTTONS
        SizedBox(height: 12),
        if (isAccepted || isCompleted)
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatScreen(
                          jobRequestId: jobRequestId,
                          chatRoomId: req['chat_room_id'],
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 18,
                  ),
                  label: Text('Message'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => HiredDriverDetailsPopup(
                        driverData: {
                          ...req,
                          'profile_picture': req['profile_picture'] != null
                              ? '${widget.baseUrl}${req['profile_picture']}'
                              : null,
                        },
                        onCancel: () async {
                          await _cancelJobRequest(req['job_request_id']);
                          await fetchJobRequests();
                        },
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                  ),
                  label: Text('More Info'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey.shade200,
                    foregroundColor: Colors.grey.shade800,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          )
        else if (!isCancelled)
          Row(
            children: [
              // Chat button
              if (hasChatRoom)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatScreen(
                            jobRequestId: jobRequestId,
                            chatRoomId: req['chat_room_id'],
                          ),
                        ),
                      );
                    },
                    icon: Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 18,
                    ),
                    label: Text('Message'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              if (hasChatRoom) SizedBox(width: 8),
              
              // Hire button
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (widget.subscription == 'Basic Plan' &&
                          distance != null &&
                          distance > 5)
                      ? null
                      : () => _showHireConfirmation(context, jobRequestId.toString(), driverName),
                  icon: Icon(
                    Icons.work_outline_rounded,
                    size: 18,
                  ),
                  label: Text('Hire'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (widget.subscription == 'Basic Plan' &&
                            distance != null &&
                            distance > 5)
                        ? Colors.grey.shade300
                        : Colors.green.shade600,
                    foregroundColor: (widget.subscription == 'Basic Plan' &&
                            distance != null &&
                            distance > 5)
                        ? Colors.grey.shade500
                        : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        
        // Premium upgrade message
        if (widget.subscription == 'Basic Plan' &&
            distance != null &&
            distance > 5)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: Colors.red.shade600,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Upgrade to Premium to hire drivers beyond 5 miles',
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  ),
);
                        }).toList(),
                    ],
                  ),
                ),
      ),
    );
  }
  void _showHireConfirmation(BuildContext context, String jobRequestId, String driverName) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Colors.green.shade600, Colors.green.shade800],
              ),
            ),
            child: Icon(
              Icons.person_add_alt_1_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          SizedBox(width: 16),
          Text(
            'Confirm Hire',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: Colors.grey.shade900,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Are you sure you want to hire',
            style: TextStyle(
              fontSize: 15,
              color: Colors.grey.shade700,
            ),
          ),
          SizedBox(height: 4),
          Text(
            driverName,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.green.shade800,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'for this job?',
            style: TextStyle(
              fontSize: 15,
              color: Colors.grey.shade700,
            ),
          ),
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.green.shade200,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: Colors.green.shade700,
                  size: 18,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'This action cannot be undone',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.green.shade800,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: Colors.grey.shade700,
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: Text(
            'Cancel',
            style: TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () async {
            Navigator.pop(context);
            await _hireDriver(int.parse(jobRequestId));
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade600,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          child: Text(
            'Yes, Hire Driver',
            style: TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
      actionsAlignment: MainAxisAlignment.spaceBetween,
    ),
  );
}
}
