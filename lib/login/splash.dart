import 'dart:async';

import 'package:flutter/material.dart';
import 'package:society_customer_app/api_service/home_schemes_api.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/profile_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/api_service/scheme_details_api.dart';
import 'package:society_customer_app/api_service/session_storage.dart';
import 'package:society_customer_app/api_service/version_api.dart';
import 'package:society_customer_app/home/home.dart';
import 'package:society_customer_app/login/login.dart';

/// Animated splash screen displaying the society emblem and a typewriter tagline
/// before checking app version (`type: 2538`) and transitioning to [HomeScreen]
/// or [LoginScreen].
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.onRequestPermissions,
    this.onLaunchUpdateUrl,
    this.versionApi,
    this.sessionStorage,
    this.loginApi,
    this.homeSchemesApi,
    this.profileApi,
    this.mySchemesApi,
    this.schemeDetailsApi,
    this.receiptsApi,
    this.paymentQrApi,
    this.paymentProofApi,
  });

  final Future<void> Function()? onRequestPermissions;
  final Future<bool> Function(String url)? onLaunchUpdateUrl;
  final VersionApi? versionApi;
  final SessionStorage? sessionStorage;
  final LoginApi? loginApi;
  final HomeSchemesApi? homeSchemesApi;
  final ProfileApi? profileApi;
  final MySchemesApi? mySchemesApi;
  final SchemeDetailsApi? schemeDetailsApi;
  final ReceiptsApi? receiptsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const String _tagline = 'SAVE NATURE BETTER FUTURE';

  late final AnimationController _logoController;
  late final Animation<double> _logoFadeAnimation;
  late final Animation<double> _logoScaleAnimation;

  late final AnimationController _typingController;
  late final Animation<int> _charCountAnimation;

  Timer? _typingStartTimer;
  Timer? _navigateTimer;
  bool _startupReady = false;
  bool _animationCompleted = false;
  bool _hasHandledNext = false;
  LoginUser? _savedUser;
  AppVersionResponse? _versionUpdate;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _logoFadeAnimation = CurvedAnimation(
      parent: _logoController,
      curve: Curves.easeOut,
    );
    _logoScaleAnimation = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: Curves.easeOut,
      ),
    );

    _typingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    _charCountAnimation = StepTween(begin: 0, end: _tagline.length).animate(
      CurvedAnimation(
        parent: _typingController,
        curve: Curves.linear,
      ),
    );

    _logoController.forward();
    _prepareStartup();

    _typingStartTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _typingController.forward().whenComplete(() {
        if (!mounted) return;
        _navigateTimer = Timer(const Duration(milliseconds: 700), () {
          if (!mounted) return;
          _animationCompleted = true;
          _tryNavigateNext();
        });
      });
    });
  }

  Future<void> _prepareStartup() async {
    final Future<void> Function() requestFn =
        widget.onRequestPermissions ??
        DeviceContextHelper.requestLocationPermission;
    final SessionStorage storage = widget.sessionStorage ?? SessionStorage();
    final VersionApi versionApi = widget.versionApi ?? VersionApi();
    final List<Object?> results = await Future.wait<Object?>([
      requestFn(),
      storage.loadUser(),
      versionApi.checkVersion(),
    ]);
    if (!mounted) return;
    _savedUser = results[1] as LoginUser?;
    _versionUpdate = results[2] as AppVersionResponse?;
    _startupReady = true;
    _tryNavigateNext();
  }

  void _tryNavigateNext() {
    if (!_startupReady || !_animationCompleted || _hasHandledNext) return;
    _hasHandledNext = true;
    final AppVersionResponse? update = _versionUpdate;
    if (update != null && update.updateRequired) {
      _showUpdateRequiredDialog(update);
      return;
    }
    _navigateToNext();
  }

  Future<void> _showUpdateRequiredDialog(AppVersionResponse update) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return PopScope(
          canPop: false,
          child: Dialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(horizontal: 28),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE6EFE2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.system_update_rounded,
                      color: kAppPrimaryColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Update Available',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: kLoginFontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    update.message.isNotEmpty
                        ? update.message
                        : 'Need to update app',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: kLoginFontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF4B5563),
                      height: 1.4,
                    ),
                  ),
                  if (update.currentVersion.isNotEmpty ||
                      update.latestVersion.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F8F7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (update.currentVersion.isNotEmpty)
                            Text(
                              'Current: ${update.currentVersion}',
                              style: const TextStyle(
                                fontFamily: kLoginFontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4B5563),
                              ),
                            ),
                          if (update.currentVersion.isNotEmpty &&
                              update.latestVersion.isNotEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '•',
                                style: TextStyle(color: Color(0xFF9CA3AF)),
                              ),
                            ),
                          if (update.latestVersion.isNotEmpty)
                            Text(
                              'Latest: ${update.latestVersion}',
                              style: const TextStyle(
                                fontFamily: kLoginFontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: kAppPrimaryColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      onPressed: () async {
                        final Future<bool> Function(String) opener =
                            widget.onLaunchUpdateUrl ??
                            VersionApi.openDownloadUrl;
                        await opener(update.downloadUrl);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kAppPrimaryColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: kLoginFontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Update Now'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _typingStartTimer?.cancel();
    _navigateTimer?.cancel();
    _logoController.dispose();
    _typingController.dispose();
    super.dispose();
  }

  void _navigateToNext() {
    final LoginUser? savedUser = _savedUser;
    final Widget destination = savedUser != null
        ? HomeScreen(
            user: savedUser,
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
            homeSchemesApi: widget.homeSchemesApi,
            profileApi: widget.profileApi,
            mySchemesApi: widget.mySchemesApi,
            schemeDetailsApi: widget.schemeDetailsApi,
            receiptsApi: widget.receiptsApi,
            paymentQrApi: widget.paymentQrApi,
            paymentProofApi: widget.paymentProofApi,
          )
        : LoginScreen(
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
            homeSchemesApi: widget.homeSchemesApi,
            profileApi: widget.profileApi,
            mySchemesApi: widget.mySchemesApi,
            schemeDetailsApi: widget.schemeDetailsApi,
            receiptsApi: widget.receiptsApi,
            paymentQrApi: widget.paymentQrApi,
            paymentProofApi: widget.paymentProofApi,
          );

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, animation, secondaryAnimation) => destination,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        textTheme: baseTheme.textTheme.apply(fontFamily: kLoginFontFamily),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/splash_bg.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, -0.08),
                        radius: 1.05,
                        colors: [
                          Color(0xFFF1F8F7),
                          Colors.white,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FadeTransition(
                        opacity: _logoFadeAnimation,
                        child: ScaleTransition(
                          scale: _logoScaleAnimation,
                          child: Image.asset(
                            'assets/images/society_logo_mark.png',
                            height: 162,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.eco_rounded,
                                size: 72,
                                color: kAppPrimaryColor,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      AnimatedBuilder(
                        animation: _charCountAnimation,
                        builder: (BuildContext context, Widget? child) {
                          final int count = _charCountAnimation.value;
                          final String visibleText = _tagline.substring(
                            0,
                            count,
                          );
                          final bool isTyping =
                              _typingController.isAnimating &&
                              count < _tagline.length;

                          return SizedBox(
                            height: 20,
                            child: RichText(
                              textAlign: TextAlign.center,
                              text: TextSpan(
                                style: const TextStyle(
                                  fontFamily: kLoginFontFamily,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: kAppPrimaryColor,
                                  letterSpacing: 0.25,
                                ),
                                children: [
                                  TextSpan(text: visibleText),
                                  if (isTyping)
                                    TextSpan(
                                      text: '|',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        color: kAppPrimaryColor.withValues(
                                          alpha: 0.75,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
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
