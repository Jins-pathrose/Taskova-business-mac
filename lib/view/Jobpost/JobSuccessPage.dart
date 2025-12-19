import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jithin/view/Jobpost/job_manage.dart';
import 'package:jithin/view/bottom_nav.dart';
import 'package:lottie/lottie.dart';
import 'package:audioplayers/audioplayers.dart';

class JobSuccessPage extends StatefulWidget {
  const JobSuccessPage({super.key});

  @override
  State<JobSuccessPage> createState() => _JobSuccessPageState();
}

class _JobSuccessPageState extends State<JobSuccessPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    // _playSuccessSound();

    Future.delayed(const Duration(seconds: 3), () {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const HomePageWithBottomNav()),
      );
    });
  }

  // void _playSuccessSound() async {
  //   await _audioPlayer.play(AssetSource('success.mp3'));
  // }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 78, 146, 249),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset('assets/Succes 2.json', height: 200),
            const SizedBox(height: 20),
             Text(
              "Job Posted Successfully!",
              style: GoogleFonts.roboto(
                color: const Color.fromARGB(255, 255, 255, 255),
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
