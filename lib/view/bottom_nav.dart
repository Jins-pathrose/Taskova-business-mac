import 'package:flutter/material.dart';
import 'package:jithin/view/dashboard.dart';
import 'package:jithin/view/my_profile.dart';


class HomePageWithBottomNav extends StatefulWidget {
  const HomePageWithBottomNav({super.key});

  @override
  State<HomePageWithBottomNav> createState() => _HomePageWithBottomNavState();
}

class _HomePageWithBottomNavState extends State<HomePageWithBottomNav> {
  int _currentIndex = 0;

  // Your existing pages
  final List<Widget> _pages = [Dashboard(), ProfilePage()];

  // On tap handler
  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  // Handle back button
  Future<bool> _onWillPop() async {
    if (_currentIndex != 0) {
      setState(() {
        _currentIndex = 0; // Switch to home
      });
      return false; // Don't pop the page
    }
    return true; // Pop if already on home
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop, // 👈 wrap your scaffold with this
      child: Scaffold(
        body: _pages[_currentIndex],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onTabTapped,
          selectedItemColor: Colors.blue,
          unselectedItemColor: Colors.grey,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
            BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      ),
    );
  }
}
