import 'package:flutter/material.dart';

class HiredDriverDetailsPopup extends StatelessWidget {
  final Map<String, dynamic> driverData;
  final Future<void> Function() onCancel;

  const HiredDriverDetailsPopup({
    super.key,
    required this.driverData,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: CircleAvatar(
                radius: 40,
                backgroundImage: driverData['profile_picture'] != null
                    ? NetworkImage(driverData['profile_picture'])
                    : null,
                child: driverData['profile_picture'] == null
                    ? Icon(Icons.person, size: 40)
                    : null,
              ),
            ),
            SizedBox(height: 12),
            Text(
              driverData['driver_name'] ?? 'No Name',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text('Phone: ${driverData['phone_number']}'),
            SizedBox(height: 4),
            Text('Address: ${driverData['address'] ?? "Not Provided"}'),
            SizedBox(height: 4),
            Text(
              'Rating: ${(driverData['average_rating'] ?? 0.0).toStringAsFixed(1)}',
            ),
            SizedBox(height: 4),
            Text(
              'Disability: ${driverData['has_disability'] == true ? "Yes" : "No"}',
            ),
            SizedBox(height: 4),
            Text(
              'British Citizen: ${driverData['is_british_citizen'] == true ? "Yes" : "No"}',
            ),
            // SizedBox(height: 8),
            // Text(
            //   'Preferred Working Address:',
            //   style: TextStyle(fontWeight: FontWeight.bold),
            // ),
            // Text(
            //   driverData['preferred_working_address'] ?? 'Not Provided',
            //   textAlign: TextAlign.center,
            // ),
            SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                await onCancel();
                Navigator.pop(context);
              },
              icon: Icon(Icons.cancel, color: Colors.red),
              label: Text(
                'Cancel Hire',
                style: TextStyle(color: Colors.red),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                side: BorderSide(color: Colors.red),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close'),
            )
          ],
        ),
      ),
    );
  }
}
