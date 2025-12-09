

import 'package:flutter/material.dart';
import 'package:animated_notch_bottom_bar/animated_notch_bottom_bar/animated_notch_bottom_bar.dart';
import 'package:jithin/Model/Notifications/notification_service.dart';
import 'package:jithin/view/dashboard.dart';
import 'package:jithin/view/my_profile.dart';


class HomePageWithBottomNav extends StatefulWidget {
  const HomePageWithBottomNav({super.key});

  @override
  State<HomePageWithBottomNav> createState() => _HomePageWithBottomNavState();
}

class _HomePageWithBottomNavState extends State<HomePageWithBottomNav> {
  final _pageController = PageController(initialPage: 0);
  final _controller = NotchBottomBarController(index: 0);
  final NotificationService _notificationService = NotificationService(); // Add this

  int _currentIndex = 0;

  // Your existing pages
  final List<Widget> _pages = [
    Dashboard(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    _startNotificationService();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _notificationService.stopNotificationService(); // Stop service when disposed
    super.dispose();
  }

  void _startNotificationService() {
    // Start notification service when home page loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notificationService.startNotificationService();
    });
  }

  // Handle back button
  Future<bool> _onWillPop() async {
    if (_currentIndex != 0) {
      _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        body: PageView(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          children: _pages,
        ),
        extendBody: true,
        bottomNavigationBar: AnimatedNotchBottomBar(
          notchBottomBarController: _controller,
          color: Colors.white,
          showLabel: true,
          textOverflow: TextOverflow.visible,
          maxLine: 1,
          shadowElevation: 5,
          kBottomRadius: 28.0,
          notchColor: const Color(0xFF2196F3),
          elevation: 8,
          bottomBarWidth: 500,
          showShadow: true,
          durationInMilliSeconds: 300,
          itemLabelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
          bottomBarItems: const [
            BottomBarItem(
              inActiveItem: Icon(
                Icons.home_outlined,
                color: Colors.grey,
              ),
              activeItem: Icon(
                Icons.home,
                color: Colors.white,
              ),
              itemLabel: 'Home',
            ),
            BottomBarItem(
              inActiveItem: Icon(
                Icons.person_outline,
                color: Colors.grey,
              ),
              activeItem: Icon(
                Icons.person,
                color: Colors.white,
              ),
              itemLabel: 'Profile',
            ),
          ],
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
            _pageController.animateToPage(
              index,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          },
          kIconSize: 24.0,
        ),
      ),
    );
  }
}