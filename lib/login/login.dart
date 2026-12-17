import 'dart:async';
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
import 'package:society_customer_app/home/home.dart';
import 'package:society_customer_app/login/legal_screens.dart';

/// Primary brand colors for the Society Customer App.
const Color kAppPrimaryColor = Color(0xFF1F6F66);
const Color kAppPrimaryLightColor = Color(0xFF2D8B80);
const Color kSurfaceTintColor = Color(0xFFF3F8F7);
const Color kInputFillColor = Color(0xFFF3F5F6);
const String kLoginFontFamily = 'Nunito';

ThemeData _nunitoLoginTheme(BuildContext context) {
  final ThemeData base = Theme.of(context);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: kLoginFontFamily),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: kLoginFontFamily),
  );
}

/// Phone number login screen with an OTP verification modal bottom sheet.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.loginApi,
    this.sessionStorage,
    this.homeSchemesApi,
    this.profileApi,
    this.mySchemesApi,
    this.schemeDetailsApi,
    this.receiptsApi,
    this.paymentQrApi,
    this.paymentProofApi,
  });

  final LoginApi? loginApi;
  final SessionStorage? sessionStorage;
  final HomeSchemesApi? homeSchemesApi;
  final ProfileApi? profileApi;
  final MySchemesApi? mySchemesApi;
  final SchemeDetailsApi? schemeDetailsApi;
  final ReceiptsApi? receiptsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final FocusNode _phoneFocusNode = FocusNode();
  late final LoginApi _loginApi;

  static final RegExp _indianMobileRegex = RegExp(r'^[6-9]\d{9}$');

  String? _phoneError;
  bool _isRequestingOtp = false;

  @override
  void initState() {
    super.initState();
    _loginApi = widget.loginApi ?? LoginApi();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _phoneFocusNode.dispose();
    super.dispose();
  }

  Future<void> _onGetOtpPressed() async {
    if (_isRequestingOtp) return;

    final String phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      setState(() {
        _phoneError = 'Please enter your mobile number';
      });
      _phoneFocusNode.requestFocus();
      return;
    }

    if (!_indianMobileRegex.hasMatch(phone)) {
      setState(() {
        _phoneError = 'Please enter a valid 10-digit Indian mobile number';
      });
      _phoneFocusNode.requestFocus();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _phoneError = null;
      _isRequestingOtp = true;
    });

    try {
      final LoginRequestOtpResponse otpResponse = await _loginApi.requestOtp(
        mobile: phone,
      );
      if (!mounted) return;
      setState(() => _isRequestingOtp = false);
      await _openOtpBottomSheet(
        phone: phone,
        fToken: otpResponse.fToken,
        deviceId: otpResponse.deviceId,
        fallbackUserId: otpResponse.userId,
        fallbackName: otpResponse.name,
        fallbackCompName: otpResponse.compName,
      );
    } on LoginApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isRequestingOtp = false;
        _phoneError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isRequestingOtp = false;
        _phoneError = 'Unable to send OTP. Please try again.';
      });
    }
  }

  Future<void> _openOtpBottomSheet({
    required String phone,
    required String fToken,
    required String deviceId,
    required int fallbackUserId,
    required String fallbackName,
    required String fallbackCompName,
  }) async {
    final LoginUser? verifiedUser = await showModalBottomSheet<LoginUser>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return _OtpVerificationSheet(
          phoneNumber: phone,
          initialFToken: fToken,
          initialDeviceId: deviceId,
          loginApi: _loginApi,
        );
      },
    );

    if (verifiedUser != null && mounted) {
      final int resolvedUid =
          verifiedUser.uid > 0 ? verifiedUser.uid : fallbackUserId;
      final LoginUser resolvedUser = verifiedUser.copyWith(
        uid: resolvedUid,
        ledId: verifiedUser.ledId > 0 ? verifiedUser.ledId : resolvedUid,
        name: verifiedUser.name.isNotEmpty ? verifiedUser.name : fallbackName,
        compName: verifiedUser.compName.isNotEmpty
            ? verifiedUser.compName
            : fallbackCompName,
        mobile: verifiedUser.mobile.isNotEmpty ? verifiedUser.mobile : phone,
        token: verifiedUser.token.isNotEmpty ? verifiedUser.token : fToken,
        deviceId: verifiedUser.deviceId.isNotEmpty
            ? verifiedUser.deviceId
            : deviceId,
      );
      await (widget.sessionStorage ?? SessionStorage()).saveUser(resolvedUser);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => HomeScreen(
            user: resolvedUser,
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
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Theme(
      data: _nunitoLoginTheme(context),
      child: Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Image.asset(
                'assets/images/splash_bg.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.36, 0.72],
                        colors: [
                          Color(0xFFE6F2F0),
                          Color(0xFFF6FAF9),
                          Colors.white,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 5),
                          const Spacer(flex: 1),
                          _buildLogoHeader(),
                          const SizedBox(height: 30),
                          Container(
                            padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: const Color(0xFFE1ECEA),
                                width: 1.1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: kAppPrimaryColor.withValues(
                                    alpha: 0.09,
                                  ),
                                  blurRadius: 28,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Log In',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    color: kAppPrimaryColor,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Center(
                                  child: Container(
                                    width: 38,
                                    height: 3.5,
                                    decoration: BoxDecoration(
                                      color: kAppPrimaryColor.withValues(
                                        alpha: 0.85,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                const Text(
                                  'Enter the mobile number',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2D3A38),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _PhoneNumberField(
                                  controller: _phoneController,
                                  focusNode: _phoneFocusNode,
                                  hasError: _phoneError != null,
                                  onChanged: (_) {
                                    if (_phoneError != null) {
                                      setState(() => _phoneError = null);
                                    }
                                  },
                                  onSubmitted: (_) =>
                                      FocusScope.of(context).unfocus(),
                                ),
                                if (_phoneError != null) ...[
                                  const SizedBox(height: 8),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.error_outline_rounded,
                                          size: 15,
                                          color: Color(0xFFB91C1C),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            _phoneError!,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: Color(0xFFB91C1C),
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 22),
                                _GradientGetOtpButton(
                                  isLoading: _isRequestingOtp,
                                  onPressed: _onGetOtpPressed,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          _buildTermsFooter(),
                          const Spacer(flex: 2),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                );
                },
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildLogoHeader() {
    return Center(
      child: Image.asset(
        'assets/images/society_logo.png',
        height: 148,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(
            Icons.eco_rounded,
            size: 64,
            color: kAppPrimaryColor,
          );
        },
      ),
    );
  }

  Widget _buildTermsFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          const Text(
            'By Continuing you agree to our',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: kLoginFontFamily,
              fontSize: 12.5,
              color: kAppPrimaryColor,
              height: 1.55,
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          const TermsAndConditionsScreen(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(4),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                  child: Text(
                    'Terms and Conditions',
                    style: TextStyle(
                      fontFamily: kLoginFontFamily,
                      fontSize: 12.5,
                      color: kAppPrimaryColor,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: kAppPrimaryColor,
                    ),
                  ),
                ),
              ),
              const Text(
                ' & ',
                style: TextStyle(
                  fontFamily: kLoginFontFamily,
                  fontSize: 12.5,
                  color: kAppPrimaryColor,
                ),
              ),
              InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          const PrivacyPolicyScreen(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(4),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                  child: Text(
                    'Privacy Policy',
                    style: TextStyle(
                      fontFamily: kLoginFontFamily,
                      fontSize: 12.5,
                      color: kAppPrimaryColor,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: kAppPrimaryColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GradientGetOtpButton extends StatelessWidget {
  const _GradientGetOtpButton({
    required this.onPressed,
    this.isLoading = false,
  });

  final VoidCallback onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kAppPrimaryColor, kAppPrimaryLightColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 52,
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Get OTP',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.3,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhoneNumberField extends StatelessWidget {
  const _PhoneNumberField({
    required this.controller,
    required this.focusNode,
    required this.hasError,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasError;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: focusNode,
      builder: (BuildContext context, Widget? child) {
        final bool isFocused = focusNode.hasFocus;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 54,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasError
                  ? const Color(0xFFB91C1C)
                  : isFocused
                      ? kAppPrimaryColor
                      : const Color(0xFF8C9296),
              width: isFocused || hasError ? 1.5 : 1.2,
            ),
          ),
          child: Row(
            children: [
              const SizedBox(width: 16),
              const Text(
                '+91',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF111827),
                ),
              ),
              Container(
                height: 24,
                width: 1.1,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                color: const Color(0xFF8C9296),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF111827),
                    letterSpacing: 0.6,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Enter mobile number',
                    hintStyle: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF6B7280),
                      letterSpacing: 0,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 14),
            ],
          ),
        );
      },
    );
  }
}

class _OtpVerificationSheet extends StatefulWidget {
  const _OtpVerificationSheet({
    required this.phoneNumber,
    required this.initialFToken,
    required this.initialDeviceId,
    required this.loginApi,
  });

  final String phoneNumber;
  final String initialFToken;
  final String initialDeviceId;
  final LoginApi loginApi;

  @override
  State<_OtpVerificationSheet> createState() => _OtpVerificationSheetState();
}

class _OtpVerificationSheetState extends State<_OtpVerificationSheet> {
  static const int _otpLength = 6;
  static const int _resendIntervalSeconds = 30;

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  late String _currentFToken;
  late String _currentDeviceId;

  Timer? _resendTimer;
  int _secondsRemaining = _resendIntervalSeconds;
  String? _otpError;
  bool _isVerifying = false;
  bool _isResending = false;

  @override
  void initState() {
    super.initState();
    _currentFToken = widget.initialFToken;
    _currentDeviceId = widget.initialDeviceId;
    _controllers = List.generate(_otpLength, (_) => TextEditingController());
    _focusNodes = List.generate(
      _otpLength,
      (int index) => FocusNode(
        onKeyEvent: (FocusNode node, KeyEvent event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace &&
              _controllers[index].text.isEmpty &&
              index > 0) {
            _controllers[index - 1].clear();
            _focusNodes[index - 1].requestFocus();
            setState(() => _otpError = null);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
      ),
    );

    _startResendTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNodes.first.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _secondsRemaining = _resendIntervalSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });
  }

  String get _currentOtp =>
      _controllers.map((TextEditingController c) => c.text).join();

  void _handleOtpChanged(int index, String value) {
    if (_otpError != null) {
      setState(() => _otpError = null);
    }

    // Handle paste of multiple digits vs typing over an already-filled box.
    if (value.length > 1) {
      final String digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.length > 2) {
        final int start = digits.length >= _otpLength ? 0 : index;
        for (int i = 0; i < digits.length && (start + i) < _otpLength; i++) {
          _controllers[start + i].text = digits[i];
        }
        final int nextIndex = (start + digits.length).clamp(0, _otpLength - 1);
        _focusNodes[nextIndex].requestFocus();
      } else if (digits.isNotEmpty) {
        final String latestDigit = digits[digits.length - 1];
        _controllers[index].value = TextEditingValue(
          text: latestDigit,
          selection: const TextSelection.collapsed(offset: 1),
        );
        if (index < _otpLength - 1) {
          _focusNodes[index + 1].requestFocus();
        }
      }
      setState(() {});
      return;
    }

    if (value.isNotEmpty && index < _otpLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  Future<void> _onVerifyPressed() async {
    final String otp = _currentOtp;
    if (otp.length < _otpLength) {
      setState(() {
        _otpError = 'Please enter the $_otpLength-digit OTP';
      });
      final int firstEmpty = _controllers.indexWhere((c) => c.text.isEmpty);
      if (firstEmpty != -1) {
        _focusNodes[firstEmpty].requestFocus();
      }
      return;
    }

    setState(() {
      _otpError = null;
      _isVerifying = true;
    });

    try {
      final LoginVerifyOtpResponse response = await widget.loginApi.verifyOtp(
        mobile: widget.phoneNumber,
        otp: otp,
        fToken: _currentFToken,
        deviceId: _currentDeviceId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(response.user);
    } on LoginApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        _otpError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        _otpError = 'OTP verification failed. Please try again.';
      });
    }
  }

  Future<void> _onResendPressed() async {
    if (_isResending) return;

    setState(() {
      _otpError = null;
      _isResending = true;
    });

    try {
      final LoginRequestOtpResponse response = await widget.loginApi.requestOtp(
        mobile: widget.phoneNumber,
      );
      if (!mounted) return;
      for (final controller in _controllers) {
        controller.clear();
      }
      setState(() {
        _isResending = false;
        _currentFToken = response.fToken;
        _currentDeviceId = response.deviceId;
      });
      _focusNodes.first.requestFocus();
      _startResendTimer();
    } on LoginApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isResending = false;
        _otpError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isResending = false;
        _otpError = 'Failed to resend OTP. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bool isOtpComplete = _currentOtp.length == _otpLength;

    return Theme(
      data: _nunitoLoginTheme(context),
      child: Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: EdgeInsets.fromLTRB(24, 12, 24, 28 + bottomInset),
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Verify OTP',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 22),
                  color: const Color(0xFF6B7280),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 14),
            RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontFamily: kLoginFontFamily,
                  fontSize: 13.5,
                  color: Color(0xFF4B5563),
                  height: 1.5,
                ),
                children: [
                  TextSpan(
                    text:
                        'Waiting to automatically detect an OTP sent to\n'
                        '+91 ${widget.phoneNumber}. ',
                  ),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Wrong Number ?',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: kAppPrimaryColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(_otpLength, (int index) {
                return Flexible(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: index == _otpLength - 1 ? 0 : 6,
                    ),
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: _OtpDigitBox(
                        controller: _controllers[index],
                        focusNode: _focusNodes[index],
                        hasError: _otpError != null,
                        onChanged: (String value) =>
                            _handleOtpChanged(index, value),
                      ),
                    ),
                  ),
                );
              }),
            ),
            if (_otpError != null) ...[
              const SizedBox(height: 10),
              Text(
                _otpError!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFFB91C1C),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_secondsRemaining > 0) ...[
                  const Text(
                    'Resend OTP in',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: kAppPrimaryColor,
                      decoration: TextDecoration.underline,
                      decorationColor: kAppPrimaryColor,
                    ),
                  ),
                  Text(
                    '$_secondsRemaining Sec',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: kAppPrimaryColor,
                    ),
                  ),
                ] else
                  GestureDetector(
                    onTap: _isResending ? null : _onResendPressed,
                    child: Text(
                      _isResending ? 'Sending...' : 'Resend OTP',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: kAppPrimaryColor,
                        decoration: TextDecoration.underline,
                        decorationColor: kAppPrimaryColor,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isVerifying ? null : _onVerifyPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isOtpComplete
                      ? kAppPrimaryColor
                      : kAppPrimaryColor.withValues(alpha: 0.45),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: kAppPrimaryColor.withValues(
                    alpha: 0.6,
                  ),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                child: _isVerifying
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text('VERIFY & CONTINUE'),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _OtpDigitBox extends StatelessWidget {
  const _OtpDigitBox({
    required this.controller,
    required this.focusNode,
    required this.hasError,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasError;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool isFilled = controller.text.isNotEmpty;

    return TextField(
      controller: controller,
      focusNode: focusNode,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
      ],
      onChanged: onChanged,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Color(0xFF111827),
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(vertical: 9),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: hasError
                ? const Color(0xFFB91C1C)
                : isFilled
                    ? kAppPrimaryColor
                    : kAppPrimaryColor.withValues(alpha: 0.65),
            width: 1.2,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: hasError ? const Color(0xFFB91C1C) : kAppPrimaryColor,
            width: 1.8,
          ),
        ),
      ),
    );
  }
}
