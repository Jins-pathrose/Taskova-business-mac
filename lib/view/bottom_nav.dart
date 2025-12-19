

import 'package:flutter/material.dart';
import 'package:animated_notch_bottom_bar/animated_notch_bottom_bar/animated_notch_bottom_bar.dart';
import 'package:jithin/Model/Notifications/notification_service.dart';
import 'package:jithin/view/Jobpost/job_manage.dart';
import 'package:jithin/view/dashboard.dart';
import 'package:jithin/view/my_profile.dart';


class HomePageWithBottomNav extends StatefulWidget {
  const HomePageWithBottomNav({super.key});

  @override
  State<HomePageWithBottomNav> createState() => _HomePageWithBottomNavState();
}

class _HomePageWithBottomNavState extends State<HomePageWithBottomNav> {
  final PageController _pageController = PageController(initialPage: 1);
  final NotificationService _notificationService = NotificationService();

  int _currentIndex = 1; // Start with middle page (Dashboard)

  // Your pages
  final List<Widget> _pages = [
    JobManagementPage(),
    Dashboard(),
    ProfilePage(),
  ];

  // Page names
  final List<String> _pageNames = [
    'My Jobs',
    'Create Job',
    'Profile',
  ];

  // Icons
  final List<IconData> _selectedIcons = [
    Icons.list_alt,
    Icons.library_add,
    Icons.person,
  ];

  final List<IconData> _unselectedIcons = [
    Icons.list_alt_outlined,
    Icons.library_add_outlined,
    Icons.person_outline,
  ];

  @override
  void initState() {
    super.initState();
    _startNotificationService();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _notificationService.stopNotificationService();
    super.dispose();
  }

  void _startNotificationService() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notificationService.startNotificationService();
    });
  }

  // Handle back button
  Future<bool> _onWillPop() async {
    if (_currentIndex != 1) { // If not on dashboard, go to dashboard
      setState(() {
        _currentIndex = 1;
      });
      _pageController.jumpToPage(1);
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
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
            color: Colors.black,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            child: Container(
              height: 65,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(
                  _pages.length,
                  (index) => _buildNavItem(index),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index) {
    final isSelected = _currentIndex == index;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
        _pageController.jumpToPage(index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected 
              ? Colors.white.withOpacity(0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? _selectedIcons[index] : _unselectedIcons[index],
              color: isSelected 
                  ? Colors.white
                  : Colors.white.withOpacity(0.6),
              size: 26,
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: isSelected
                  ? Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        _pageNames[index],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}