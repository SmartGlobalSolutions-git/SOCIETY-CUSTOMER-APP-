import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/home_schemes_api.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/profile_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/api_service/scheme_details_api.dart';
import 'package:society_customer_app/api_service/session_storage.dart';
import 'package:society_customer_app/api_service/share_certificate_api.dart';
import 'package:society_customer_app/home/app_bottom_nav_bar.dart';
import 'package:society_customer_app/home/certificates_screen.dart';
import 'package:society_customer_app/home/complaints_screen.dart';
import 'package:society_customer_app/home/help_support_screen.dart';
import 'package:society_customer_app/home/information_screen.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/profile_screen.dart';
import 'package:society_customer_app/home/receipt_screen.dart';
import 'package:society_customer_app/home/scheme_account_details_screen.dart';
import 'package:society_customer_app/home/society_schemes_screen.dart';
import 'package:society_customer_app/login/legal_screens.dart';
import 'package:society_customer_app/login/login.dart';

const Color kHomeBannerYellowColor = Color(0xFFEEE28B);
const Color kServiceCardBorderColor = Color(0xFFBDB37B);
const Color kSchemeLinkGoldColor = Color(0xFF8C6D1F);

/// Customer home screen shown after successful OTP login.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.user,
    this.loginApi,
    this.sessionStorage,
    this.homeSchemesApi,
    this.profileApi,
    this.mySchemesApi,
    this.schemeDetailsApi,
    this.receiptsApi,
    this.paymentQrApi,
    this.paymentProofApi,
    this.certificateApi,
  });

  final LoginUser? user;
  final LoginApi? loginApi;
  final SessionStorage? sessionStorage;
  final HomeSchemesApi? homeSchemesApi;
  final ProfileApi? profileApi;
  final MySchemesApi? mySchemesApi;
  final SchemeDetailsApi? schemeDetailsApi;
  final ReceiptsApi? receiptsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;
  final ShareCertificateApi? certificateApi;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  MySchemeAccount _selectedScheme = MySchemesScreen.sampleSchemes.first;
  List<HomeSchemeItem> _homeSchemes = const <HomeSchemeItem>[];
  HomeSchemeItem? _selectedHomeScheme;
  String _homeMemId = '';
  String _homeEmptyMessage = 'Schemes not found';
  bool _isLoadingHomeSchemes = false;
  String? _homeSchemesError;
  int _activeMenuIndex = 0;
  bool _isLoggingOut = false;

  bool get _usesRemoteHomeSchemes =>
      widget.user != null && !DemoAccountHelper.isDemoUser(widget.user);

  @override
  void initState() {
    super.initState();
    if (_usesRemoteHomeSchemes) {
      _loadHomeSchemes();
    }
  }

  Future<void> _loadHomeSchemes() async {
    final LoginUser? currentUser = widget.user;
    if (currentUser == null || DemoAccountHelper.isDemoUser(currentUser)) {
      return;
    }

    setState(() {
      _isLoadingHomeSchemes = true;
      _homeSchemesError = null;
    });

    final HomeSchemesApi api = widget.homeSchemesApi ?? HomeSchemesApi();
    try {
      final HomeSchemesResponse response =
          await api.fetchHomeSchemes(user: currentUser);
      if (!mounted) return;
      final String resolvedMemId = response.memId.isNotEmpty
          ? response.memId
          : currentUser.displayMemberId;
      final HomeSchemeItem? firstScheme =
          response.schemes.isNotEmpty ? response.schemes.first : null;
      setState(() {
        _homeSchemes = response.schemes;
        _selectedHomeScheme = firstScheme;
        _homeMemId = resolvedMemId;
        _homeEmptyMessage = 'Schemes not found';
        if (firstScheme != null) {
          _selectedScheme = firstScheme.toMySchemeAccount(memId: resolvedMemId);
        }
        _isLoadingHomeSchemes = false;
      });
    } on HomeSchemesApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _homeSchemes = const <HomeSchemeItem>[];
        _selectedHomeScheme = null;
        _homeSchemesError = error.message;
        _isLoadingHomeSchemes = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _homeSchemes = const <HomeSchemeItem>[];
        _selectedHomeScheme = null;
        _homeSchemesError = 'Failed to load schemes.';
        _isLoadingHomeSchemes = false;
      });
    }
  }

  Future<void> _confirmLogout() async {
    if (_isLoggingOut) return;
    // Close the drawer before showing the centered confirmation popup.
    Navigator.of(context).pop();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: kAppPrimaryColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: kAppPrimaryColor,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Log out',
                  style: TextStyle(
                    fontFamily: kLoginFontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Are you sure to logout?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: kLoginFontFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF4B5563),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(false),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF111827),
                          side: const BorderSide(color: Color(0xFFD1D5DB)),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: const TextStyle(
                            fontFamily: kLoginFontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('No'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kAppPrimaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: const TextStyle(
                            fontFamily: kLoginFontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Yes'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed == true && mounted) {
      await _handleLogout();
    }
  }

  Future<void> _handleLogout() async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);

    final NavigatorState navigator = Navigator.of(context);
    final LoginUser? currentUser = widget.user;
    if (currentUser != null &&
        (currentUser.uid > 0 || currentUser.ledId > 0) &&
        currentUser.token.isNotEmpty) {
      try {
        await (widget.loginApi ?? LoginApi()).logout(user: currentUser);
      } catch (error) {
        debugPrint('[HomeScreen] Logout API error ignored: $error');
      }
    }

    await (widget.sessionStorage ?? SessionStorage()).clearUser();

    if (!mounted) return;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => LoginScreen(
          loginApi: widget.loginApi,
          sessionStorage: widget.sessionStorage,
          homeSchemesApi: widget.homeSchemesApi,
          profileApi: widget.profileApi,
          mySchemesApi: widget.mySchemesApi,
          schemeDetailsApi: widget.schemeDetailsApi,
          receiptsApi: widget.receiptsApi,
          paymentQrApi: widget.paymentQrApi,
          paymentProofApi: widget.paymentProofApi,
        ),
      ),
      (Route<dynamic> route) => false,
    );
  }

  static const List<_ServiceItem> _services = [
    _ServiceItem(
      title: 'My\nSchemes',
      assetPath: 'assets/images/account_detail.png',
    ),
    _ServiceItem(
      title: 'Receipt',
      assetPath: 'assets/images/transactions.png',
    ),
    _ServiceItem(
      title: 'Society\nSchemes',
      assetPath: 'assets/images/interest.png',
    ),
    _ServiceItem(
      title: 'Information',
      assetPath: 'assets/images/information.png',
    ),
    _ServiceItem(
      title: 'Complaint',
      assetPath: 'assets/images/complaint.png',
    ),
    _ServiceItem(
      title: 'Certificate',
      assetPath: 'assets/images/certificate.png',
    ),
  ];

  List<_ServiceItem> get _visibleServices {
    if (!DemoAccountHelper.isDemoUser(widget.user)) {
      return _services;
    }
    return _services.where((_ServiceItem item) {
      final String label = item.title.replaceAll('\n', ' ');
      return label != 'My Schemes' &&
          label != 'Society Schemes' &&
          label != 'Certificate';
    }).toList();
  }

  void _onServiceTap(BuildContext context, _ServiceItem service) {
    final String label = service.title.replaceAll('\n', ' ');
    if (label == 'My Schemes') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => MySchemesScreen(
            user: widget.user,
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
            mySchemesApi: widget.mySchemesApi,
            schemeDetailsApi: widget.schemeDetailsApi,
            receiptsApi: widget.receiptsApi,
            paymentQrApi: widget.paymentQrApi,
            paymentProofApi: widget.paymentProofApi,
            selectedScheme: _selectedScheme.id > 0 ? _selectedScheme : null,
          ),
        ),
      );
      return;
    }

    if (label == 'Receipt') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => ReceiptScreen(
            scheme: _selectedScheme.id > 0 ? _selectedScheme : null,
            user: widget.user,
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
            mySchemesApi: widget.mySchemesApi,
            schemeDetailsApi: widget.schemeDetailsApi,
            receiptsApi: widget.receiptsApi,
            paymentQrApi: widget.paymentQrApi,
            paymentProofApi: widget.paymentProofApi,
          ),
        ),
      );
      return;
    }

    if (label == 'Society Schemes') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const SocietySchemesScreen(),
        ),
      );
      return;
    }

    if (label == 'Information') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const InformationScreen(),
        ),
      );
      return;
    }

    if (label == 'Complaint') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const ComplaintsScreen(),
        ),
      );
      return;
    }

    if (label == 'Certificate') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => CertificatesScreen(
            user: widget.user,
            certificateApi: widget.certificateApi,
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$label selected',
          style: const TextStyle(fontFamily: kLoginFontFamily),
        ),
        backgroundColor: kAppPrimaryColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 1),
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
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: kAppPrimaryColor,
        ),
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: Colors.white,
          extendBody: true,
          drawer: _buildSideMenuDrawer(context),
          bottomNavigationBar: AppBottomNavBar(
            currentIndex: 0,
            user: widget.user,
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
            profileApi: widget.profileApi,
            mySchemesApi: widget.mySchemesApi,
            schemeDetailsApi: widget.schemeDetailsApi,
            receiptsApi: widget.receiptsApi,
            paymentQrApi: widget.paymentQrApi,
            paymentProofApi: widget.paymentProofApi,
            selectedScheme: _selectedScheme.id > 0 ? _selectedScheme : null,
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopHeader(context),
              _buildMemberBanner(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    24,
                    18,
                    24,
                    kFloatingNavBottomClearance,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Services',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        itemCount: _visibleServices.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 18,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1.0,
                        ),
                        itemBuilder: (BuildContext context, int index) {
                          final _ServiceItem item = _visibleServices[index];
                          return _ServiceCard(
                            item: item,
                            onTap: () => _onServiceTap(context, item),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context) {
    return Container(
      color: kAppPrimaryColor,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 16, 22),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () {
                      _scaffoldKey.currentState?.openDrawer();
                    },
                    icon: const Icon(
                      Icons.menu_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                    tooltip: 'Menu',
                  ),
                  InkWell(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'No new notifications',
                            style: TextStyle(fontFamily: kLoginFontFamily),
                          ),
                          backgroundColor: kAppPrimaryColor,
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.notifications_active_outlined,
                        color: kAppPrimaryColor,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.user != null &&
                  widget.user!.compName.trim().isNotEmpty)
                Text(
                  widget.user!.compName.trim().toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.25,
                  ),
                )
              else ...[
                const Text(
                  'RURAL AND URBAN MULTI STATE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'AGRICULTURE CO-OPERATIVE SOCIETY LTD',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    height: 1.25,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMemberBanner() {
    final LoginUser? loggedInUser = widget.user;
    final String displayName =
        (loggedInUser != null && loggedInUser.name.isNotEmpty)
            ? loggedInUser.name
            : 'Akhil Mohan';
    final String memberId = (loggedInUser != null &&
            loggedInUser.displayMemberId.isNotEmpty)
        ? loggedInUser.displayMemberId
        : 'RUMSAC001';

    return Container(
      color: kHomeBannerYellowColor,
      padding: const EdgeInsets.fromLTRB(20, 14, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 3),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontFamily: kLoginFontFamily,
                          fontSize: 14,
                          color: kAppPrimaryColor,
                        ),
                        children: [
                          const TextSpan(
                            text: 'Shareholder ID - ',
                            style: TextStyle(fontWeight: FontWeight.w500),
                          ),
                          TextSpan(
                            text: memberId,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Image.asset(
                'assets/images/society_logo.png',
                height: 76,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.eco_rounded,
                    size: 50,
                    color: kAppPrimaryColor,
                  );
                },
              ),
            ],
          ),
          if (!DemoAccountHelper.isDemoUser(loggedInUser)) ...[
            const SizedBox(height: 8),
            const Text(
              'Select Schemes',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: kAppPrimaryColor,
              ),
            ),
          const SizedBox(height: 6),
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFD5D9C4),
                width: 1.0,
              ),
            ),
            child: _buildHomeSchemesDropdown(),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_rounded,
                    color: kAppPrimaryLightColor,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Scheme Balance',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '₹',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: kAppPrimaryColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _usesRemoteHomeSchemes
                          ? (_selectedHomeScheme?.formattedBalance ?? '0')
                          : _selectedScheme.schemeBalance,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: kAppPrimaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!_usesRemoteHomeSchemes || _selectedHomeScheme != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) =>
                        SchemeAccountDetailsScreen(
                      scheme: _selectedScheme,
                      user: widget.user,
                      schemeDetailsApi: widget.schemeDetailsApi,
                      receiptsApi: widget.receiptsApi,
                      paymentQrApi: widget.paymentQrApi,
                      paymentProofApi: widget.paymentProofApi,
                    ),
                  ),
                );
              },
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View Scheme Details',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: kSchemeLinkGoldColor,
                      decoration: TextDecoration.underline,
                      decorationColor: kSchemeLinkGoldColor,
                    ),
                  ),
                  SizedBox(width: 4),
                  Text(
                    '→',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: kSchemeLinkGoldColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
          ],
        ],
      ),
    );
  }

  Widget _buildHomeSchemesDropdown() {
    if (!_usesRemoteHomeSchemes) {
      return DropdownButtonHideUnderline(
        child: DropdownButton<MySchemeAccount>(
          value: _selectedScheme,
          isExpanded: true,
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(12),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFF374151),
            size: 24,
          ),
          style: const TextStyle(
            fontFamily: kLoginFontFamily,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
          items: MySchemesScreen.sampleSchemes
              .map(
                (MySchemeAccount scheme) => DropdownMenuItem<MySchemeAccount>(
                  value: scheme,
                  child: Text(scheme.dropdownTitle),
                ),
              )
              .toList(),
          onChanged: (MySchemeAccount? value) {
            if (value != null) {
              setState(() => _selectedScheme = value);
            }
          },
        ),
      );
    }

    if (_isLoadingHomeSchemes) {
      return const Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: kAppPrimaryColor,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Loading schemes...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B7280),
              ),
            ),
          ),
        ],
      );
    }

    if (_homeSchemesError != null) {
      return InkWell(
        onTap: _loadHomeSchemes,
        child: Row(
          children: [
            Expanded(
              child: Text(
                _homeSchemesError!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: kLoginFontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.refresh_rounded,
              size: 19,
              color: kAppPrimaryColor,
            ),
          ],
        ),
      );
    }

    if (_homeSchemes.isEmpty) {
      return Row(
        children: [
          Expanded(
            child: Text(
              _homeEmptyMessage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B7280),
              ),
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFF9CA3AF),
            size: 24,
          ),
        ],
      );
    }

    return DropdownButtonHideUnderline(
      child: DropdownButton<HomeSchemeItem>(
        value: _selectedHomeScheme,
        isExpanded: true,
        dropdownColor: Colors.white,
        borderRadius: BorderRadius.circular(12),
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          color: Color(0xFF374151),
          size: 24,
        ),
        style: const TextStyle(
          fontFamily: kLoginFontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1F2937),
        ),
        selectedItemBuilder: (BuildContext context) {
          return _homeSchemes.map((HomeSchemeItem scheme) {
            return Align(
              alignment: Alignment.centerLeft,
              child: Text(
                scheme.schemeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList();
        },
        items: _homeSchemes
            .map(
              (HomeSchemeItem scheme) => DropdownMenuItem<HomeSchemeItem>(
                value: scheme,
                child: Text(
                  scheme.schemeName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: (HomeSchemeItem? value) {
          if (value != null) {
            setState(() {
              _selectedHomeScheme = value;
              _selectedScheme = value.toMySchemeAccount(memId: _homeMemId);
            });
          }
        },
      ),
    );
  }

  Widget _buildSideMenuDrawer(BuildContext context) {
    final LoginUser? loggedInUser = widget.user;
    final String memberName =
        (loggedInUser != null && loggedInUser.name.isNotEmpty)
            ? loggedInUser.name
            : 'Society Member';
    final String initials = _initialsFor(memberName);

    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: kAppPrimaryColor,
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 22),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Close menu',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: kSchemeBadgeLimeColor,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: kAppPrimaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              memberName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Shareholder ID · ${(widget.user != null && widget.user!.displayMemberId.isNotEmpty) ? widget.user!.displayMemberId : 'M-0142'}',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.white.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              children: [
                if (!DemoAccountHelper.isDemoUser(loggedInUser))
                  _DrawerMenuTile(
                    icon: Icons.search_rounded,
                    label: 'Explore Schemes',
                    isSelected: _activeMenuIndex == 0,
                    onTap: () {
                      setState(() => _activeMenuIndex = 0);
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              const SocietySchemesScreen(),
                        ),
                      );
                    },
                  ),
                _DrawerMenuTile(
                  icon: Icons.person_outline_rounded,
                  label: 'My Profile',
                  isSelected: _activeMenuIndex == 1,
                  onTap: () {
                    setState(() => _activeMenuIndex = 1);
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => ProfileScreen(
                          user: widget.user,
                          loginApi: widget.loginApi,
                          sessionStorage: widget.sessionStorage,
                          profileApi: widget.profileApi,
                          mySchemesApi: widget.mySchemesApi,
                          schemeDetailsApi: widget.schemeDetailsApi,
                          receiptsApi: widget.receiptsApi,
                          paymentQrApi: widget.paymentQrApi,
                          paymentProofApi: widget.paymentProofApi,
                          selectedScheme:
                              _selectedScheme.id > 0 ? _selectedScheme : null,
                        ),
                      ),
                    );
                  },
                ),
                _DrawerMenuTile(
                  icon: Icons.privacy_tip_outlined,
                  label: 'Privacy Policy',
                  isSelected: _activeMenuIndex == 2,
                  onTap: () {
                    setState(() => _activeMenuIndex = 2);
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            const PrivacyPolicyScreen(),
                      ),
                    );
                  },
                ),
                _DrawerMenuTile(
                  icon: Icons.description_outlined,
                  label: 'Terms and Conditions',
                  isSelected: _activeMenuIndex == 3,
                  onTap: () {
                    setState(() => _activeMenuIndex = 3);
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            const TermsAndConditionsScreen(),
                      ),
                    );
                  },
                ),
                _DrawerMenuTile(
                  icon: Icons.support_agent_rounded,
                  label: 'Help & Support',
                  isSelected: _activeMenuIndex == 4,
                  onTap: () {
                    setState(() => _activeMenuIndex = 4);
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => HelpSupportScreen(
                          user: widget.user,
                          certificateApi: widget.certificateApi,
                        ),
                      ),
                    );
                  },
                ),
                _DrawerMenuTile(
                  icon: Icons.logout_rounded,
                  label: _isLoggingOut ? 'Logging out...' : 'Log out',
                  isSelected: false,
                  foregroundColor: const Color(0xFFDC2626),
                  onTap: _confirmLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initialsFor(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SM';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }
}

class _DrawerMenuTile extends StatelessWidget {
  const _DrawerMenuTile({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final Color effectiveColor = foregroundColor ?? kAppPrimaryColor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: isSelected ? kSchemeBadgeLimeColor : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 21,
                  color: effectiveColor,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                      color: effectiveColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceItem {
  const _ServiceItem({
    required this.title,
    required this.assetPath,
  });

  final String title;
  final String assetPath;
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.item,
    required this.onTap,
  });

  final _ServiceItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: kServiceCardBorderColor,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  item.assetPath,
                  width: 34,
                  height: 34,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.apps_rounded,
                      size: 30,
                      color: kAppPrimaryColor,
                    );
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  item.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF111827),
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
