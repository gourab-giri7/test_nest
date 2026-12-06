import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:test_nest/core/utils/theme/theme.dart';
import 'package:test_nest/core/widgets/glass_ui.dart';
import 'package:test_nest/feature/domain/common/presentation/screen/login/controller/login_controller.dart';
import 'package:test_nest/routes/app_routes.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _progressAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  bool _viewingAbout = false;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2300),
    );

    _progressAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOutCubic,
    );

    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      ),
    );

    _animController.forward();

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (!_viewingAbout) {
          _navigateNext();
        }
      }
    });
  }

  void _openAbout() async {
    _viewingAbout = true;
    _animController.stop();
    await Get.toNamed(AppRoutes.aboutApp);
    _viewingAbout = false;
    if (!mounted) return;
    if (_animController.isCompleted) {
      _navigateNext();
    } else {
      _animController.forward();
    }
  }

  void _navigateNext() {
    if (!mounted) return;
    final controller = context.read<LoginController>();

    final String nextRoute;
    if (controller.isLogined) {
      if (controller.role == "teacher" || controller.role == "owner") {
        nextRoute = AppRoutes.teacherDashboard;
      } else if (controller.role == "student") {
        nextRoute = AppRoutes.studentDashboard;
      } else {
        nextRoute = AppRoutes.roleSelection;
      }
    } else {
      nextRoute = AppRoutes.roleSelection;
    }

    Get.offNamed(nextRoute);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: GlassBackdrop(
        orbColors: const [
          AppColors.primary,
          AppColors.secondary,
          AppColors.mint,
        ],
        child: Stack(
          children: [
            // Subtle floating glass badges
            Positioned(
              top: 90,
              left: 32,
              child: _FloatingBadge(
                icon: Icons.auto_stories_rounded,
                angle: -0.15,
              ),
            ),

            // Top-right Info / About Button
            Positioned(
              top: 48,
              right: 20,
              child: SafeArea(
                child: IconButton(
                  tooltip: 'About App',
                  icon: GlassContainer(
                    padding: const EdgeInsets.all(8),
                    borderRadius: 12,
                    opacity: 0.78,
                    child: const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.primaryDark,
                      size: 20,
                    ),
                  ),
                  onPressed: _openAbout,
                ),
              ),
            ),
            Positioned(
              top: 150,
              right: 34,
              child: _FloatingBadge(
                icon: Icons.workspace_premium_rounded,
                angle: 0.18,
              ),
            ),
            Positioned(
              bottom: 140,
              left: 42,
              child: _FloatingBadge(
                icon: Icons.analytics_outlined,
                angle: 0.12,
              ),
            ),
            Positioned(
              bottom: 120,
              right: 36,
              child: _FloatingBadge(
                icon: Icons.verified_user_outlined,
                angle: -0.14,
              ),
            ),

            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Elevated Frosted Glass Logo Container
                          GlassContainer(
                            width: 144,
                            height: 144,
                            padding: const EdgeInsets.all(20),
                            borderRadius: 36,
                            opacity: 0.84,
                            child: Image.asset(
                              'assets/images/appLogo.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Image.asset(
                                'assets/images/logo.png',
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.school_rounded,
                                  size: 68,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 26),

                          // Brand Pill Badge
                          GlassContainer(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            borderRadius: 30,
                            opacity: 0.85,
                            tintColor: AppColors.primarySoft,
                            child: const Text(
                              'SMART COACHING & EXAM PLATFORM',
                              style: TextStyle(
                                color: AppColors.primaryDark,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Test Nest Two-Tone Title
                          RichText(
                            text: const TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Test ',
                                  style: TextStyle(
                                    color: AppColors.text,
                                    fontSize: 40,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -1.0,
                                  ),
                                ),
                                TextSpan(
                                  text: 'Nest',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 40,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Slogan
                          const Text(
                            'Learn  •  Assess  •  Excel',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2.0,
                            ),
                          ),
                          const SizedBox(height: 48),

                          // Modern Pastel Progress Bar
                          AnimatedBuilder(
                            animation: _progressAnimation,
                            builder: (context, child) {
                              final pct = (_progressAnimation.value * 100)
                                  .clamp(0, 100)
                                  .toInt();
                              return Column(
                                children: [
                                  Container(
                                    height: 7,
                                    width: min(size.width * 0.64, 240),
                                    decoration: BoxDecoration(
                                      color: AppColors.border,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: _progressAnimation.value
                                          .clamp(0.06, 1.0),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: AppGradients.primary,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.primary
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Initializing workspace... $pct%',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingBadge extends StatelessWidget {
  final IconData icon;
  final double angle;

  const _FloatingBadge({required this.icon, required this.angle});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: GlassContainer(
        width: 52,
        height: 52,
        borderRadius: 16,
        opacity: 0.72,
        child: Icon(
          icon,
          color: AppColors.primary.withValues(alpha: 0.45),
          size: 24,
        ),
      ),
    );
  }
}
