import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/splash_controller.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.controller,
  });

  final SplashController controller;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await widget.controller.initialize();
      if (!mounted) return;

      switch (widget.controller.status) {
        case SplashStatus.authenticated:
          Navigator.of(context).pushReplacementNamed(AppRoutes.home);
          break;
        case SplashStatus.unauthenticated:
          Navigator.of(context).pushReplacementNamed(AppRoutes.home);
          break;
        case SplashStatus.initial:
        case SplashStatus.loading:
        case SplashStatus.error:
          break;
      }
    });
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isError = widget.controller.status == SplashStatus.error;

        return Scaffold(
          backgroundColor: const Color(AppColors.background),
          body: SafeArea(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFFFF), Color(AppColors.surface)],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        AppConstants.logoAsset,
                        width: 136,
                        height: 136,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.shield_outlined,
                          size: 130,
                          color: Color(AppColors.darkBlue),
                        ),
                      ),
                      const SizedBox(height: 20),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                          ),
                          children: [
                            TextSpan(
                              text: 'Aurex',
                              style: TextStyle(color: Color(AppColors.darkBlue)),
                            ),
                            TextSpan(
                              text: 'Safe',
                              style: TextStyle(color: Color(AppColors.orange)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppLocalizations.translateEnglish(AppConstants.appTagline),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          color: Color(AppColors.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 76),
                      if (isError) ...[
                        Text(
                          widget.controller.errorMessage ?? 'حدث خطأ غير متوقع.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            color: Color(AppColors.error),
                          ),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: widget.controller.retry,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(AppColors.darkBlue),
                            side: const BorderSide(
                              color: Color(AppColors.darkBlue),
                            ),
                          ),
                          child: const Text(
                            'إعادة المحاولة',
                            style: TextStyle(fontFamily: 'Poppins'),
                          ),
                        ),
                      ] else ...[
                        const SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Color(AppColors.orange),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          AppLocalizations.translateEnglish('Loading...'),
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            color: Color(AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
