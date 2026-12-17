import 'package:flutter/material.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/profile_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/api_service/scheme_details_api.dart';
import 'package:society_customer_app/api_service/session_storage.dart';
import 'package:society_customer_app/home/home.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/profile_screen.dart';
import 'package:society_customer_app/home/receipt_screen.dart';
import 'package:society_customer_app/login/login.dart';

class _NavItemSpec {
  const _NavItemSpec({
    required this.label,
    required this.assetPath,
    required this.fallbackIcon,
  });

  final String label;
  final String assetPath;
  final IconData fallbackIcon;
}

/// Extra bottom padding applied to scrollable screen bodies so their last item
/// can scroll completely clear of [AppBottomNavBar] when `extendBody: true`.
const double kFloatingNavBottomClearance = 94;

/// Floating pill bottom navigation bar shared across Home, My Schemes,
/// Receipts, and Profile screens.
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    this.user,
    this.loginApi,
    this.sessionStorage,
    this.profileApi,
    this.mySchemesApi,
    this.schemeDetailsApi,
    this.receiptsApi,
    this.paymentQrApi,
    this.paymentProofApi,
    this.selectedScheme,
  });

  final int currentIndex;
  final LoginUser? user;
  final LoginApi? loginApi;
  final SessionStorage? sessionStorage;
  final ProfileApi? profileApi;
  final MySchemesApi? mySchemesApi;
  final SchemeDetailsApi? schemeDetailsApi;
  final ReceiptsApi? receiptsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;
  final MySchemeAccount? selectedScheme;

  static const List<_NavItemSpec> _items = <_NavItemSpec>[
    _NavItemSpec(
      label: 'Home',
      assetPath: 'assets/images/nav_home.png',
      fallbackIcon: Icons.home_outlined,
    ),
    _NavItemSpec(
      label: 'My Schemes',
      assetPath: 'assets/images/nav_schemes.png',
      fallbackIcon: Icons.currency_rupee_rounded,
    ),
    _NavItemSpec(
      label: 'Receipts',
      assetPath: 'assets/images/nav_receipts.png',
      fallbackIcon: Icons.receipt_long_outlined,
    ),
    _NavItemSpec(
      label: 'Profile',
      assetPath: 'assets/images/nav_profile.png',
      fallbackIcon: Icons.account_circle_outlined,
    ),
  ];

  void _onTap(BuildContext context, int targetIndex) {
    if (targetIndex == currentIndex) return;

    final NavigatorState navigator = Navigator.of(context);
    if (targetIndex == 0) {
      if (navigator.canPop()) {
        navigator.popUntil((Route<dynamic> route) => route.isFirst);
      } else {
        navigator.pushReplacement(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => HomeScreen(
              user: user,
              loginApi: loginApi,
              sessionStorage: sessionStorage,
              mySchemesApi: mySchemesApi,
              schemeDetailsApi: schemeDetailsApi,
              receiptsApi: receiptsApi,
              paymentQrApi: paymentQrApi,
              paymentProofApi: paymentProofApi,
            ),
          ),
        );
      }
      return;
    }

    late final Widget destination;
    switch (targetIndex) {
      case 1:
        destination = MySchemesScreen(
          user: user,
          loginApi: loginApi,
          sessionStorage: sessionStorage,
          mySchemesApi: mySchemesApi,
          schemeDetailsApi: schemeDetailsApi,
          receiptsApi: receiptsApi,
          paymentQrApi: paymentQrApi,
          paymentProofApi: paymentProofApi,
        );
      case 2:
        final MySchemeAccount? activeScheme =
            (selectedScheme != null && selectedScheme!.id > 0)
                ? selectedScheme
                : null;
        destination = ReceiptScreen(
          scheme: activeScheme,
          user: user,
          loginApi: loginApi,
          sessionStorage: sessionStorage,
          mySchemesApi: mySchemesApi,
          schemeDetailsApi: schemeDetailsApi,
          receiptsApi: receiptsApi,
          paymentQrApi: paymentQrApi,
          paymentProofApi: paymentProofApi,
        );
      case 3:
      default:
        destination = ProfileScreen(
          user: user,
          loginApi: loginApi,
          sessionStorage: sessionStorage,
          profileApi: profileApi,
          mySchemesApi: mySchemesApi,
          schemeDetailsApi: schemeDetailsApi,
          receiptsApi: receiptsApi,
          paymentQrApi: paymentQrApi,
          paymentProofApi: paymentProofApi,
        );
    }

    final PageRouteBuilder<void> route = PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) =>
          destination,
      transitionsBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) =>
          FadeTransition(opacity: animation, child: child),
    );

    if (currentIndex == 0) {
      navigator.push(route);
    } else {
      navigator.pushReplacement(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: kAppPrimaryColor,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: (DemoAccountHelper.isDemoUser(user)
                    ? const <int>[0, 2, 3]
                    : const <int>[0, 1, 2, 3])
                .map((int tabIndex) {
              final _NavItemSpec item = _items[tabIndex];
              final bool isSelected = tabIndex == currentIndex;
              return Expanded(
                child: InkWell(
                  onTap: () => _onTap(context, tabIndex),
                  borderRadius: BorderRadius.circular(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: isSelected
                            ? const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              )
                            : null,
                        padding: EdgeInsets.all(isSelected ? 5.5 : 5),
                        child: Image.asset(
                          item.assetPath,
                          color: isSelected
                              ? kAppPrimaryColor
                              : Colors.white.withValues(alpha: 0.95),
                          fit: BoxFit.contain,
                          errorBuilder: (
                            BuildContext context,
                            Object error,
                            StackTrace? stackTrace,
                          ) {
                            return Icon(
                              item.fallbackIcon,
                              size: 19,
                              color: isSelected
                                  ? kAppPrimaryColor
                                  : Colors.white.withValues(alpha: 0.95),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: kLoginFontFamily,
                          fontSize: 10.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
