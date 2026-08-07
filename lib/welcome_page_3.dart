import 'package:flutter/material.dart';
import 'package:malaysia_go_application/signup_page.dart';
import 'welcome_page.dart';
import 'welcome_page_2.dart';
import 'signup_page.dart';

class WelcomePage3 extends StatelessWidget {
  const WelcomePage3({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 20),

              // Main Discover, Collect & Connect illustration
              SizedBox(
                height: 650,
                child: Transform.translate(
                  offset: const Offset(0, 20),
                  child: Center(
                    child: Image.asset(
                      'assets/images/welcome_page_2.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Get Started Button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SignUpPage(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF064A86),
                    foregroundColor: Colors.white,
                    elevation: 5,
                    shadowColor: const Color(0x55064A86),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Get Started',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 10),
                      Icon(
                        Icons.arrow_forward,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // Page Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Page 1
                  _IndicatorDot(
                    isActive: false,
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const WelcomePage(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(width: 8),

                  // Page 2
                  _IndicatorDot(
                    isActive: false,
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const WelcomePage2(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(width: 8),

                  // Page 3 - Current Page
                  _IndicatorDot(
                    isActive: true,
                    onTap: () {
                      // Already on Page 3
                    },
                  ),
                ],
              ),

              const SizedBox(height: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndicatorDot extends StatelessWidget {
  final bool isActive;
  final VoidCallback? onTap;

  const _IndicatorDot({
    required this.isActive,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: isActive ? 10 : 9,
          height: isActive ? 10 : 9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive
                ? const Color(0xFFFFB51B)
                : const Color(0xFFE4E5EA),
          ),
        ),
      ),
    );
  }
}