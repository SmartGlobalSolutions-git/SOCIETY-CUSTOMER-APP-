import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/profile_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/api_service/scheme_details_api.dart';
import 'package:society_customer_app/api_service/session_storage.dart';
import 'package:society_customer_app/home/app_bottom_nav_bar.dart';
import 'package:society_customer_app/home/certificates_screen.dart';
import 'package:society_customer_app/home/help_support_screen.dart';
import 'package:society_customer_app/home/home.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/login/login.dart';

/// Displays member personal details (`type: 2544`), KYC details, and profile
/// editing (`type: 2545`) for `name`, `email`, and `address`.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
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

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ProfileData? _profile;
  bool _isLoading = false;
  bool _isSigningOut = false;

  bool get _hasMemberContext =>
      widget.user != null || widget.profileApi != null;

  @override
  void initState() {
    super.initState();
    if (widget.user != null) {
      _profile = ProfileData.fromUser(widget.user!);
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    final LoginUser? currentUser = widget.user;
    if (currentUser == null) return;

    setState(() => _isLoading = true);
    final ProfileApi api = widget.profileApi ?? ProfileApi();
    try {
      final ProfileData fetched = await api.fetchProfile(user: currentUser);
      if (!mounted) return;
      setState(() {
        _profile = fetched;
        _isLoading = false;
      });
    } on ProfileApiException catch (error) {
      debugPrint('[ProfileScreen] Fetch profile error: ${error.message}');
      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _openEditProfileBottomSheet() async {
    final LoginUser? currentUser = widget.user;
    if (currentUser == null) return;
    final ProfileData current = _profile ?? ProfileData.fromUser(currentUser);

    final ProfileUpdateResponse? updated =
        await showModalBottomSheet<ProfileUpdateResponse>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return _EditProfileBottomSheet(
          user: currentUser,
          initialName: current.name,
          initialEmail: current.email,
          initialAddress: current.address,
          profileApi: widget.profileApi ?? ProfileApi(),
        );
      },
    );

    if (updated == null || !mounted) return;
    setState(() {
      _profile = current.copyWith(
        name: updated.name.isNotEmpty ? updated.name : current.name,
        email: updated.email,
        address: updated.address,
      );
    });

    final LoginUser updatedUser = currentUser.copyWith(
      name: updated.name.isNotEmpty ? updated.name : currentUser.name,
      email: updated.email,
    );
    await (widget.sessionStorage ?? SessionStorage()).saveUser(updatedUser);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated.errorMsg.isNotEmpty
              ? updated.errorMsg
              : 'Profile updated successfully',
          style: const TextStyle(fontFamily: kLoginFontFamily),
        ),
        backgroundColor: kAppPrimaryColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    if (_isSigningOut) return;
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
    if (confirmed != true || !mounted) return;

    setState(() => _isSigningOut = true);
    final NavigatorState navigator = Navigator.of(context);
    final LoginUser? currentUser = widget.user;
    if (currentUser != null &&
        (currentUser.uid > 0 || currentUser.ledId > 0) &&
        currentUser.token.isNotEmpty) {
      try {
        await (widget.loginApi ?? LoginApi()).logout(user: currentUser);
      } catch (error) {
        debugPrint('[ProfileScreen] Logout API error ignored: $error');
      }
    }
    await (widget.sessionStorage ?? SessionStorage()).clearUser();
    if (!mounted) return;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => LoginScreen(
          loginApi: widget.loginApi,
          sessionStorage: widget.sessionStorage,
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

  String _initialLetter(String name) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return 'M';
    return trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final ProfileData? activeProfile = _profile;

    final String displayName = _hasMemberContext
        ? ((activeProfile != null && activeProfile.name.isNotEmpty)
            ? activeProfile.name
            : 'Society Member')
        : 'Akhil Mohan';
    final String memberId = _hasMemberContext
        ? ((activeProfile != null && activeProfile.memId.isNotEmpty)
            ? activeProfile.memId
            : 'RUMSAC001')
        : 'RUMSAC001';
    final String email = _hasMemberContext
        ? ((activeProfile != null && activeProfile.email.isNotEmpty)
            ? activeProfile.email
            : 'Not provided')
        : 'akil@gmail.com';
    final String phone = _hasMemberContext
        ? ((activeProfile != null && activeProfile.phone.isNotEmpty)
            ? activeProfile.phone
            : 'Not provided')
        : '9876543210';
    final String society =
        _hasMemberContext ? (activeProfile?.society.trim() ?? '') : '';
    final String address = _hasMemberContext
        ? ((activeProfile != null && activeProfile.address.isNotEmpty)
            ? activeProfile.address
            : 'Not provided')
        : '9/250, Krishna Nagar, Irugur';
    final String memberSince = _hasMemberContext
        ? ((activeProfile != null && activeProfile.memberSince.isNotEmpty)
            ? activeProfile.memberSince
            : 'Not provided')
        : '27 September 2025';
    final String pan = _hasMemberContext
        ? ((activeProfile != null && activeProfile.pan.isNotEmpty)
            ? activeProfile.pan
            : 'Not provided')
        : 'ABCDE12345';
    final String aadhar = _hasMemberContext
        ? ((activeProfile != null && activeProfile.aadhar.isNotEmpty)
            ? activeProfile.aadhar
            : 'Not provided')
        : '1234 5678 9012';
    final bool hasKyc =
        pan != 'Not provided' || aadhar != 'Not provided';
    final bool isDemoUser = DemoAccountHelper.isDemoUser(widget.user);

    return Theme(
      data: baseTheme.copyWith(
        textTheme: baseTheme.textTheme.apply(fontFamily: kLoginFontFamily),
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: kAppPrimaryColor,
        ),
        child: Scaffold(
          backgroundColor: kSchemePageBackgroundColor,
          extendBody: true,
          appBar: AppBar(
            backgroundColor: kAppPrimaryColor,
            foregroundColor: Colors.white,
            elevation: 0,
            titleSpacing: 4,
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              tooltip: 'Back',
            ),
            title: const Text(
              'Profile',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 19,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            actions: [
              if (widget.user != null)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Center(
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        onTap: _openEditProfileBottomSheet,
                        borderRadius: BorderRadius.circular(20),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 15,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Edit',
                                style: TextStyle(
                                  fontFamily: kLoginFontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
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
          body: RefreshIndicator(
            color: kAppPrimaryColor,
            onRefresh: _loadProfile,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                16,
                16,
                16,
                kFloatingNavBottomClearance,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isLoading) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: const LinearProgressIndicator(
                        minHeight: 2.5,
                        color: kAppPrimaryColor,
                        backgroundColor: kSchemeBadgeLimeColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  _buildMemberHeaderCard(
                    displayName: displayName,
                    memberId: memberId,
                    memberSince: memberSince,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _ProfileStatTile(
                          label: 'Member status',
                          value: 'Active',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ProfileStatTile(
                          label: 'KYC status',
                          value: hasKyc ? 'Verified' : 'Pending',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Contact details',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ProfileGroupedCard(
                    rows: [
                      _ProfileKeyValueRow(
                        label: 'Mobile',
                        value: phone,
                      ),
                      _ProfileKeyValueRow(
                        label: 'Email',
                        value: email,
                      ),
                      if (society.isNotEmpty)
                        _ProfileKeyValueRow(
                          label: 'Society',
                          value: society,
                        ),
                      _ProfileKeyValueRow(
                        label: 'Address',
                        value: address,
                        valueMuted: address == 'Not provided',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'KYC details',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ProfileGroupedCard(
                    rows: [
                      _ProfileKeyValueRow(
                        label: 'KYC status',
                        badgeText: hasKyc ? 'Verified' : 'Pending',
                        badgePositive: hasKyc,
                      ),
                      _ProfileKeyValueRow(
                        label: 'PAN Number',
                        value: pan,
                      ),
                      _ProfileKeyValueRow(
                        label: 'Aadhaar',
                        value: aadhar,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Account shortcuts',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!isDemoUser) ...[
                    _ProfileShortcutCard(
                      icon: Icons.workspace_premium_outlined,
                      title: 'Certificates',
                      subtitle: 'Shareholder certificate',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (BuildContext context) =>
                                CertificatesScreen(user: widget.user),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  _ProfileShortcutCard(
                    icon: Icons.headset_mic_outlined,
                    title: 'Help & Support',
                    subtitle: 'Member desk & FAQs',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              HelpSupportScreen(user: widget.user),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: _isSigningOut ? null : _confirmSignOut,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8E5)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.logout_rounded,
                              size: 18,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _isSigningOut ? 'Signing out...' : 'Sign out',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: AppBottomNavBar(
            currentIndex: 3,
            user: widget.user,
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
            profileApi: widget.profileApi,
            mySchemesApi: widget.mySchemesApi,
            schemeDetailsApi: widget.schemeDetailsApi,
            receiptsApi: widget.receiptsApi,
            paymentQrApi: widget.paymentQrApi,
            paymentProofApi: widget.paymentProofApi,
            selectedScheme: widget.selectedScheme,
          ),
        ),
      ),
    );
  }

  Widget _buildMemberHeaderCard({
    required String displayName,
    required String memberId,
    required String memberSince,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: kHomeBannerYellowColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: kSchemeBadgeLimeColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  _initialLetter(displayName),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1F2937),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 3),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontFamily: kLoginFontFamily,
                          fontSize: 13.5,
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
            ],
          ),
          const SizedBox(height: 14),
          Divider(
            height: 1,
            color: kAppPrimaryColor.withValues(alpha: 0.14),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: kSchemeBadgeLimeColor,
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 13,
                      color: kAppPrimaryColor,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Active Member',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Joined ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kAppPrimaryColor,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        memberSince,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: kAppPrimaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditProfileBottomSheet extends StatefulWidget {
  const _EditProfileBottomSheet({
    required this.user,
    required this.initialName,
    required this.initialEmail,
    required this.initialAddress,
    required this.profileApi,
  });

  final LoginUser user;
  final String initialName;
  final String initialEmail;
  final String initialAddress;
  final ProfileApi profileApi;

  @override
  State<_EditProfileBottomSheet> createState() =>
      _EditProfileBottomSheetState();
}

class _EditProfileBottomSheetState extends State<_EditProfileBottomSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _emailController = TextEditingController(text: widget.initialEmail);
    _addressController = TextEditingController(text: widget.initialAddress);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _onSavePressed() async {
    if (_isSaving) return;
    final String name = _nameController.text.trim();
    final String email = _emailController.text.trim();
    final String address = _addressController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorText = 'Please enter your name');
      return;
    }

    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _errorText = 'Please enter a valid email address');
      return;
    }

    setState(() {
      _errorText = null;
      _isSaving = true;
    });

    try {
      final ProfileUpdateResponse response =
          await widget.profileApi.updateProfile(
        user: widget.user,
        name: name,
        email: email,
        address: address,
      );
      if (!mounted) return;
      Navigator.of(context).pop(response);
    } on ProfileApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error.message;
        _isSaving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Failed to update profile. Please try again.';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 22 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: kAppPrimaryColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.edit_rounded,
                    color: kAppPrimaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Edit Profile',
                    style: TextStyle(
                      fontFamily: kLoginFontFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                ),
                IconButton(
                  onPressed:
                      _isSaving ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 22),
                  color: const Color(0xFF6B7280),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 16),
            _EditField(
              label: 'Name',
              hintText: 'Enter name',
              controller: _nameController,
              enabled: !_isSaving,
            ),
            const SizedBox(height: 12),
            _EditField(
              label: 'Email',
              hintText: 'Enter email',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              enabled: !_isSaving,
            ),
            const SizedBox(height: 12),
            _EditField(
              label: 'Address',
              hintText: 'Enter address',
              controller: _addressController,
              maxLines: 3,
              enabled: !_isSaving,
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: const TextStyle(
                  fontFamily: kLoginFontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _isSaving ? null : () => Navigator.of(context).pop(),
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
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _onSavePressed,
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
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EditField extends StatelessWidget {
  const _EditField({
    required this.label,
    required this.hintText,
    required this.controller,
    this.keyboardType,
    this.maxLines = 1,
    this.enabled = true,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: kLoginFontFamily,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: const TextStyle(
            fontFamily: kLoginFontFamily,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF111827),
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(
              fontFamily: kLoginFontFamily,
              fontSize: 13.5,
              color: Color(0xFF9CA3AF),
            ),
            filled: true,
            fillColor: const Color(0xFFFCFCFC),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFD8CE9B)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: kAppPrimaryColor, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileStatTile extends StatelessWidget {
  const _ProfileStatTile({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: kSchemeSageSurfaceColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileKeyValueRow {
  const _ProfileKeyValueRow({
    required this.label,
    this.value,
    this.badgeText,
    this.badgePositive = true,
    this.valueMuted = false,
  });

  final String label;
  final String? value;
  final String? badgeText;
  final bool badgePositive;
  final bool valueMuted;
}

class _ProfileGroupedCard extends StatelessWidget {
  const _ProfileGroupedCard({required this.rows});

  final List<_ProfileKeyValueRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8E5)),
      ),
      child: Column(
        children: List<Widget>.generate(rows.length, (int index) {
          final _ProfileKeyValueRow row = rows[index];
          final bool isLast = index == rows.length - 1;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: row.badgeText != null
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: row.badgePositive
                                      ? kSchemeSageSurfaceColor
                                      : const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Text(
                                  row.badgeText!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: row.badgePositive
                                        ? kAppPrimaryColor
                                        : const Color(0xFF92400E),
                                  ),
                                ),
                              )
                            : Text(
                                row.value ?? '',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: row.valueMuted
                                      ? FontWeight.w500
                                      : FontWeight.w700,
                                  color: row.valueMuted
                                      ? const Color(0xFF6B7280)
                                      : const Color(0xFF111827),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!isLast)
                const Divider(height: 1, color: Color(0xFFE5EAE8)),
            ],
          );
        }),
      ),
    );
  }
}

class _ProfileShortcutCard extends StatelessWidget {
  const _ProfileShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8E5)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: kSchemeSageSurfaceColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: kAppPrimaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFF4B5563),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
