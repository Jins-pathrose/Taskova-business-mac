import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:jithin/Model/api_config.dart';
import 'package:jithin/view/Specific_detailed/requesting_class.dart';
import 'package:jithin/view/chat.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DriverListPage extends StatefulWidget {
  final int jobId;
  final String authToken;
  final double? businessLatitude;
  final double? businessLongitude;
  final int? businessID;
  final String? subscription;
  

  const DriverListPage({
    Key? key,
    required this.jobId,
    required this.authToken,
    this.businessLatitude,
    this.businessLongitude,
    this.businessID,
    required this.subscription,
  }) : super(key: key);

  @override
  State<DriverListPage> createState() => _DriverListPageState();
}

class _DriverListPageState extends State<DriverListPage> {
  String? _authToken;
  bool _isLoading = true;
  String? _errorMessage;
  List<Driver> _drivers = [];
  Set<int> _requestingDrivers = {}; // Track which drivers have pending requests

  @override
  void initState() {
    super.initState();
    _loadTokenAndFetchDrivers();

    // Debug: Print widget parameters
    print('Widget parameters:');
    print('Job ID: ${widget.jobId}');
    print('Business ID: ${widget.businessID}');
    print('Business Lat: ${widget.businessLatitude}');
    print('Business Lng: ${widget.businessLongitude}');
  }

  Future<void> _loadTokenAndFetchDrivers() async {
    setState(() => _isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    _authToken = prefs.getString('access_token');

    // Debug: Print available SharedPreferences keys
    print('Available SharedPreferences keys: ${prefs.getKeys()}');
    print('Auth token: ${_authToken?.substring(0, 20)}...');

    if (_authToken == null) {
      setState(() {
        _errorMessage = "Not logged in.";
        _isLoading = false;
      });
      return;
    }

    try {
      await _fetchDrivers();
    } catch (e) {
      setState(() {
        _errorMessage = 'Error fetching drivers: $e';
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Map<String, String> _getAuthHeaders() {
    return {
      'Authorization': 'Bearer $_authToken',
      'Content-Type': 'application/json',
    };
  }

  Future<void> _fetchDrivers() async {
    var url = (ApiConfig.fulldriverlist);
    final response = await http.get(Uri.parse(url), headers: _getAuthHeaders());

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      final List<Driver> fetchedDrivers =
          data.map((json) => Driver.fromJson(json)).toList();

      // Calculate distance if business location is available
      if (widget.businessLatitude != null && widget.businessLongitude != null) {
        for (var driver in fetchedDrivers) {
          driver.distance = Geolocator.distanceBetween(
            widget.businessLatitude!,
            widget.businessLongitude!,
            driver.latitude,
            driver.longitude,
          );
        }

        // Sort drivers by nearest
        fetchedDrivers.sort((a, b) => a.distance!.compareTo(b.distance!));
      }

      setState(() {
        _drivers = fetchedDrivers;
      });
      await _updateDriverRequestStatuses(widget.jobId);
    } else {
      throw Exception('Failed to load drivers: ${response.statusCode}');
    }
  }

  Future<void> _verifyCurrentUser() async {
    try {
      // Try to get current user info to verify the token and user
      final response = await http.get(
        Uri.parse(
         ApiConfig.userprofile,
        ), // Adjust endpoint as needed
        headers: _getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final userData = json.decode(response.body);
        print('Current user data: $userData');
      } else {
        print('Failed to get user data: ${response.statusCode}');
        print('Response: ${response.body}');
      }
    } catch (e) {
      print('Error verifying user: $e');
    }
  }

  Future<void> _updateDriverRequestStatuses(int jobId) async {
    final url =
        '${ApiConfig.jobapplication}$jobId/';

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: _getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final List<dynamic> requestData = json.decode(response.body);

        setState(() {
          for (var item in requestData) {
            final driverData = item['driver'];
            final int driverId = driverData['id'];
            final String status = item['status'];
            final int? chatRoomId = item['chat_room_id'];

            final index = _drivers.indexWhere((d) => d.id == driverId);
            if (index != -1) {
              _drivers[index].requestStatus = status;
              _drivers[index].chatRoomId = chatRoomId;
            }
          }
        });
      } else {
        print('Failed to fetch request statuses: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching request statuses: $e');
    }
  }

  Future<void> _sendJobRequest(int driverId) async {
    if (widget.businessID == null) {
      _showSnackBar('Business ID is required', isError: true);
      return;
    }

    setState(() {
      _requestingDrivers.add(driverId);
    });

    try {
      var headers = _getAuthHeaders();

      var request = http.Request(
        'POST',
        Uri.parse('${ApiConfig.sendingrequest}'),
      );

      request.body = json.encode({
        "job_id": widget.jobId,
        "driver_id": driverId,
        "business_id": widget.businessID,
      });

      request.headers.addAll(headers);

      http.StreamedResponse response = await request.send();

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseBody = await response.stream.bytesToString();
        final data = json.decode(responseBody);

        final String status = data['status'] ?? 'pending';
        final int? chatRoomId = data['chat_room_id'];

        // Update the specific driver with new status + chatRoomId
        setState(() {
          final index = _drivers.indexWhere((d) => d.id == driverId);
          if (index != -1) {
            _drivers[index].requestStatus = status;
            _drivers[index].chatRoomId = chatRoomId;
          }
        });

        _showSnackBar('Job request sent successfully!');
      } else {
        final errorBody = await response.stream.bytesToString();
        _showSnackBar(
          'Failed to send job request: ${response.statusCode} - $errorBody',
          isError: true,
        );
      }
    } catch (e) {
      _showSnackBar('Error sending job request: $e', isError: true);
    } finally {
      setState(() {
        _requestingDrivers.remove(driverId);
      });
    }
  }

  void _navigateToChat(int chatRoomId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(chatRoomId: chatRoomId),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: Duration(seconds: 3),
      ),
    );
  }

  void _showRequestConfirmationDialog(Driver driver) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Send Job Request'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Send job request to:'),
              SizedBox(height: 8),
              Text(driver.name, style: TextStyle(fontWeight: FontWeight.bold)),
              Text(driver.preferredAddress),
              if (driver.distance != null) ...[
                SizedBox(height: 4),
                Text(
                  'Distance: ${(driver.distance! / 1609.344).toStringAsFixed(2)} miles',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _sendJobRequest(driver.id);
              },
              child: Text('Send Request'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(_errorMessage!),
                    SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadTokenAndFetchDrivers,
                      child: Text('Retry'),
                    ),
                  ],
                ),
              )
              : _drivers.isEmpty
              ? Center(
                child: Text(
                  'No drivers available',
                  style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                ),
              )
              : ListView.builder(
                itemCount: _drivers.length,
                itemBuilder: (context, index) {
                  final driver = _drivers[index];
                  final isRequesting = _requestingDrivers.contains(driver.id);

                  return Card(
                    margin: const EdgeInsets.all(8),
                    elevation: 2,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundImage: NetworkImage(
                          driver.profilePicture ??
                              'https://via.placeholder.com/150',
                        ),
                        onBackgroundImageError: (_, __) {},
                        child:
                            driver.profilePicture == null
                                ? Icon(Icons.person)
                                : null,
                      ),
                      title: Text(
                        driver.name,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Text(driver.preferredAddress),
                          if (driver.distance != null)
                            Text(
                              'Distance: ${(driver.distance! / 1609.344).toStringAsFixed(2)} miles',
                              style: TextStyle(color: Colors.blue[600]),
                            ),
                          Text(
                            'Experience: ${driver.drivingDuration} yrs',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                          Text(
                            'Rating: ${driver.averageRating.toStringAsFixed(1)} ⭐',
                          ),
                          Row(
                            children: [
                              Icon(
                                 driver.hasDisability
                                          ? Icons.accessible
                                          : Icons.accessibility_new,
                                    
                                color:
                                    driver.hasDisability
                                        ? Colors.red
                                        : const Color.fromARGB(255, 4, 164, 76),
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Disability: ${driver.hasDisability ? "Yes" : "No"}',
                              
                              ),

                              
                            ],
                          ),
                        ],
                      ),
                      
                      trailing: (widget.subscription == null ||
           widget.subscription!.isEmpty ||
           widget.subscription == 'Premium Plan')
    ? Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (driver.requestStatus == null)
            isRequesting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : ElevatedButton(
                    onPressed: () =>
                        _showRequestConfirmationDialog(driver),
                    child: const Text('Request'),
                  )
          else
            Text(
              driver.requestStatus!.toUpperCase(),
              style: TextStyle(
                color: driver.requestStatus == 'pending'
                    ? Colors.orange
                    : driver.requestStatus == 'accepted'
                        ? Colors.green
                        : Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          const SizedBox(width: 8),
          if (driver.chatRoomId != null)
            ElevatedButton(
              onPressed: () => _navigateToChat(driver.chatRoomId!),
              child: const Text('Chat'),
            ),
        ],
      )
    : ElevatedButton(
        onPressed: null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.grey,
          foregroundColor: Colors.white,
        ),
        child: const Text('Premium Required'),
      ),


                      contentPadding: EdgeInsets.all(16),
                    ),
                  );
                },
              ),
    );
  }
}

// driver_list_controller.dart
// import 'dart:convert';
// import 'dart:developer';
// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:http/http.dart' as http;
// import 'package:jithin/Model/api_config.dart';
// import 'package:jithin/view/Specific_detailed/requesting_class.dart';
// import 'package:jithin/view/chat.dart';
// import 'package:shared_preferences/shared_preferences.dart';

// class DriverListController extends GetxController {
//   // Observable variables
//   final isLoading = true.obs;
//   final errorMessage = ''.obs;
//   final drivers = <Driver>[].obs;
//   final requestingDrivers = <int>{}.obs;
//   final authToken = ''.obs;
  
//   // Parameters
//   late int jobId;
//   late String subscription;
//   double? businessLatitude;
//   double? businessLongitude;
//   int? businessID;

//   @override
//   void onInit() {
//     super.onInit();
//     loadTokenAndFetchDrivers();
    
//     // Debug: Print widget parameters
//     print('Widget parameters:');
//     print('Job ID: $jobId');
//     print('Business ID: $businessID');
//     print('Business Lat: $businessLatitude');
//     print('Business Lng: $businessLongitude');
//   }

//   void initializeParameters({
//     required int jobId,
//     required String subscription,
//     double? businessLatitude,
//     double? businessLongitude,
//     int? businessID,
//   }) {
//     this.jobId = jobId;
//     this.subscription = subscription;
//     this.businessLatitude = businessLatitude;
//     this.businessLongitude = businessLongitude;
//     this.businessID = businessID;
//   }

//   Future<void> loadTokenAndFetchDrivers() async {
//     isLoading.value = true;
//     errorMessage.value = '';

//     final prefs = await SharedPreferences.getInstance();
//     authToken.value = prefs.getString('access_token') ?? '';

//     // Debug: Print available SharedPreferences keys
//     print('Available SharedPreferences keys: ${prefs.getKeys()}');
//     print('Auth token: ${authToken.value.length > 20 ? authToken.value.substring(0, 20) : authToken.value}...');

//     if (authToken.value.isEmpty) {
//       errorMessage.value = "Not logged in.";
//       isLoading.value = false;
//       return;
//     }

//     try {
//       await fetchDrivers();
//     } catch (e) {
//       errorMessage.value = 'Error fetching drivers: $e';
//     } finally {
//       isLoading.value = false;
//     }
//   }

//   Map<String, String> getAuthHeaders() {
//     return {
//       'Authorization': 'Bearer ${authToken.value}',
//       'Content-Type': 'application/json',
//     };
//   }

//   Future<void> fetchDrivers() async {
//     var url = ApiConfig.fulldriverlist;
//     final response = await http.get(Uri.parse(url), headers: getAuthHeaders());

//     if (response.statusCode == 200) {
//       final List<dynamic> data = json.decode(response.body);
//       final List<Driver> fetchedDrivers =
//           data.map((json) => Driver.fromJson(json)).toList();

//       // Calculate distance if business location is available
//       if (businessLatitude != null && businessLongitude != null) {
//         for (var driver in fetchedDrivers) {
//           driver.distance = Geolocator.distanceBetween(
//             businessLatitude!,
//             businessLongitude!,
//             driver.latitude,
//             driver.longitude,
//           );
//         }

//         // Sort drivers by nearest
//         fetchedDrivers.sort((a, b) => a.distance!.compareTo(b.distance!));
//       }

//       drivers.value = fetchedDrivers;
//       await updateDriverRequestStatuses(jobId);
//     } else {
//       throw Exception('Failed to load drivers: ${response.statusCode}');
//     }
//   }

//   Future<void> verifyCurrentUser() async {
//     try {
//       final response = await http.get(
//         Uri.parse(ApiConfig.userprofile),
//         headers: getAuthHeaders(),
//       );

//       if (response.statusCode == 200) {
//         final userData = json.decode(response.body);
//         print('Current user data: $userData');
//       } else {
//         print('Failed to get user data: ${response.statusCode}');
//         print('Response: ${response.body}');
//       }
//     } catch (e) {
//       print('Error verifying user: $e');
//     }
//   }

//   Future<void> updateDriverRequestStatuses(int jobId) async {
//     final url = '${ApiConfig.jobapplication}$jobId/';

//     try {
//       final response = await http.get(
//         Uri.parse(url),
//         headers: getAuthHeaders(),
//       );

//       if (response.statusCode == 200) {
//         final List<dynamic> requestData = json.decode(response.body);

//         for (var item in requestData) {
//           final driverData = item['driver'];
//           final int driverId = driverData['id'];
//           final String status = item['status'];
//           final int? chatRoomId = item['chat_room_id'];

//           final index = drivers.indexWhere((d) => d.id == driverId);
//           if (index != -1) {
//             drivers[index].requestStatus = status;
//             drivers[index].chatRoomId = chatRoomId;
//           }
//         }
//         drivers.refresh(); // Notify observers
//       } else {
//         print('Failed to fetch request statuses: ${response.statusCode}');
//       }
//     } catch (e) {
//       print('Error fetching request statuses: $e');
//     }
//   }

//   Future<void> sendJobRequest(int driverId) async {
//     if (businessID == null) {
//       showSnackBar('Business ID is required', isError: true);
//       return;
//     }

//     requestingDrivers.add(driverId);

//     try {
//       var headers = getAuthHeaders();

//       var request = http.Request(
//         'POST',
//         Uri.parse(ApiConfig.sendingrequest),
//       );

//       request.body = json.encode({
//         "job_id": jobId,
//         "driver_id": driverId,
//         "business_id": businessID,
//       });

//       request.headers.addAll(headers);

//       http.StreamedResponse response = await request.send();

//       if (response.statusCode == 200 || response.statusCode == 201) {
//         final responseBody = await response.stream.bytesToString();
//         final data = json.decode(responseBody);

//         final String status = data['status'] ?? 'pending';
//         final int? chatRoomId = data['chat_room_id'];

//         // Update the specific driver with new status + chatRoomId
//         final index = drivers.indexWhere((d) => d.id == driverId);
//         if (index != -1) {
//           drivers[index].requestStatus = status;
//           drivers[index].chatRoomId = chatRoomId;
//           drivers.refresh(); // Notify observers
//         }

//         showSnackBar('Job request sent successfully!');
//       } else {
//         final errorBody = await response.stream.bytesToString();
//         showSnackBar(
//           'Failed to send job request: ${response.statusCode} - $errorBody',
//           isError: true,
//         );
//       }
//     } catch (e) {
//       showSnackBar('Error sending job request: $e', isError: true);
//     } finally {
//       requestingDrivers.remove(driverId);
//     }
//   }

//   void navigateToChat(int chatRoomId) {
//     Get.to(() => ChatScreen(chatRoomId: chatRoomId));
//   }

//   void showSnackBar(String message, {bool isError = false}) {
//     Get.snackbar(
//       isError ? 'Error' : 'Success',
//       message,
//       backgroundColor: isError ? Colors.red : Colors.green,
//       colorText: Colors.white,
//       duration: const Duration(seconds: 3),
//       snackPosition: SnackPosition.BOTTOM,
//     );
//   }

//   void showRequestConfirmationDialog(Driver driver) {
//     Get.dialog(
//       AlertDialog(
//         title: const Text('Send Job Request'),
//         content: Column(
//           mainAxisSize: MainAxisSize.min,
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             const Text('Send job request to:'),
//             const SizedBox(height: 8),
//             Text(driver.name, style: const TextStyle(fontWeight: FontWeight.bold)),
//             Text(driver.preferredAddress),
//             if (driver.distance != null) ...[
//               const SizedBox(height: 4),
//               Text(
//                 'Distance: ${(driver.distance! / 1609.344).toStringAsFixed(2)} miles',
//                 style: TextStyle(color: Colors.grey[600]),
//               ),
//             ],
//           ],
//         ),
//         actions: [
//           TextButton(
//             onPressed: () => Get.back(),
//             child: const Text('Cancel'),
//           ),
//           ElevatedButton(
//             onPressed: () {
//               Get.back();
//               sendJobRequest(driver.id);
//             },
//             child: const Text('Send Request'),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // driver_list_page.dart
// class DriverListPage extends StatelessWidget {
//   final int jobId;
//   final String authToken;
//   final double? businessLatitude;
//   final double? businessLongitude;
//   final int? businessID;
//   final String? subscription;

//   const DriverListPage({
//     Key? key,
//     required this.jobId,
//     required this.authToken,
//     this.businessLatitude,
//     this.businessLongitude,
//     this.businessID,
//     required this.subscription,
//   }) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     // Initialize controller
//     final controller = Get.put(DriverListController());
//     controller.initializeParameters(
//       jobId: jobId,
//       subscription: subscription ?? '',
//       businessLatitude: businessLatitude,
//       businessLongitude: businessLongitude,
//       businessID: businessID,
//     );

//     return Scaffold(
//       body: Obx(() {
//         if (controller.isLoading.value) {
//           return const Center(child: CircularProgressIndicator());
//         }

//         if (controller.errorMessage.value.isNotEmpty) {
//           return Center(
//             child: Column(
//               mainAxisAlignment: MainAxisAlignment.center,
//               children: [
//                 Text(controller.errorMessage.value),
//                 const SizedBox(height: 16),
//                 ElevatedButton(
//                   onPressed: controller.loadTokenAndFetchDrivers,
//                   child: const Text('Retry'),
//                 ),
//               ],
//             ),
//           );
//         }

//         if (controller.drivers.isEmpty) {
//           return Center(
//             child: Text(
//               'No drivers available',
//               style: TextStyle(fontSize: 18, color: Colors.grey[600]),
//             ),
//           );
//         }

//         return ListView.builder(
//           itemCount: controller.drivers.length,
//           itemBuilder: (context, index) {
//             final driver = controller.drivers[index];
//             final isRequesting = controller.requestingDrivers.contains(driver.id);

//             return Card(
//               margin: const EdgeInsets.all(8),
//               elevation: 2,
//               child: ListTile(
//                 leading: CircleAvatar(
//                   backgroundImage: NetworkImage(
//                     driver.profilePicture ?? 'https://via.placeholder.com/150',
//                   ),
//                   onBackgroundImageError: (_, __) {},
//                   child: driver.profilePicture == null ? const Icon(Icons.person) : null,
//                 ),
//                 title: Text(
//                   driver.name,
//                   style: const TextStyle(fontWeight: FontWeight.bold),
//                 ),
//                 subtitle: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     if (driver.distance != null)
//                       Text(
//                         'Distance: ${(driver.distance! / 1609.344).toStringAsFixed(2)} miles',
//                         style: TextStyle(color: Colors.blue[600]),
//                       ),
//                     Text(
//                       'Experience: ${driver.drivingDuration} yrs',
//                       style: TextStyle(color: Colors.grey[600]),
//                     ),
//                     Text(
//                       'Rating: ${driver.averageRating.toStringAsFixed(1)} ⭐',
//                     ),
//                     Row(
//                       children: [
//                         Icon(
//                           driver.hasDisability ? Icons.accessible : Icons.accessibility_new,
//                           color: driver.hasDisability
//                               ? Colors.red
//                               : const Color.fromARGB(255, 4, 164, 76),
//                           size: 18,
//                         ),
//                         const SizedBox(width: 6),
//                         Text(
//                           'Disability: ${driver.hasDisability ? "Yes" : "No"}',
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//                 trailing: (subscription == null ||
//                         subscription!.isEmpty ||
//                         subscription == 'Premium Plan')
//                     ? Row(
//                         mainAxisSize: MainAxisSize.min,
//                         children: [
//                           if (driver.requestStatus == null)
//                             isRequesting
//                                 ? const SizedBox(
//                                     width: 24,
//                                     height: 24,
//                                     child: CircularProgressIndicator(strokeWidth: 2),
//                                   )
//                                 : ElevatedButton(
//                                     onPressed: () =>
//                                         controller.showRequestConfirmationDialog(driver),
//                                     child: const Text('Request'),
//                                   )
//                           else
//                             Text(
//                               driver.requestStatus!.toUpperCase(),
//                               style: TextStyle(
//                                 color: driver.requestStatus == 'pending'
//                                     ? Colors.orange
//                                     : driver.requestStatus == 'accepted'
//                                         ? Colors.green
//                                         : Colors.red,
//                                 fontWeight: FontWeight.bold,
//                               ),
//                             ),
//                           const SizedBox(width: 8),
//                           if (driver.chatRoomId != null)
//                             ElevatedButton(
//                               onPressed: () => controller.navigateToChat(driver.chatRoomId!),
//                               child: const Text('Chat'),
//                             ),
//                         ],
//                       )
//                     : ElevatedButton(
//                         onPressed: null,
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: Colors.grey,
//                           foregroundColor: Colors.white,
//                         ),
//                         child: const Text('Premium Required'),
//                       ),
//                 contentPadding: const EdgeInsets.all(16),
//               ),
//             );
//           },
//         );
//       }),
//     );
//   }
// }
