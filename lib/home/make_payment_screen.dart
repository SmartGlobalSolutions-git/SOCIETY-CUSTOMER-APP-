import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/submit_payment_proof_screen.dart';
import 'package:society_customer_app/login/login.dart';

/// Displays live UPI QR code & UPI ID from `type: 2535`, bank transfer details,
/// gallery download, and navigation to submit payment proof.
class MakePaymentScreen extends StatefulWidget {
  const MakePaymentScreen({
    super.key,
    required this.scheme,
    this.user,
    this.receiptId,
    this.ledId,
    this.receiptsApi,
    this.paymentQrApi,
    this.paymentProofApi,
    this.pickImageOverride,
    this.pickImageBytesOverride,
    this.saveImageToGalleryOverride,
  });

  final MySchemeAccount scheme;
  final LoginUser? user;
  final int? receiptId;
  final int? ledId;
  final ReceiptsApi? receiptsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;
  final Future<String?> Function()? pickImageOverride;
  final Future<Uint8List?> Function()? pickImageBytesOverride;
  final Future<bool> Function(Uint8List bytes, String fileName)?
      saveImageToGalleryOverride;

  @override
  State<MakePaymentScreen> createState() => _MakePaymentScreenState();
}

class _MakePaymentScreenState extends State<MakePaymentScreen> {
  static const MethodChannel _galleryChannel = MethodChannel(
    'com.societyshareholder.app/gallery',
  );

  bool _bankDetailsExpanded = false;
  bool _isLoadingQr = true;
  bool _isSavingQr = false;
  String? _qrError;
  PaymentQrResponse? _qrData;

  PaymentQrApi get _paymentQrApi => widget.paymentQrApi ?? PaymentQrApi();

  @override
  void initState() {
    super.initState();
    _loadPaymentQr();
  }

  Future<void> _loadPaymentQr() async {
    setState(() {
      _isLoadingQr = true;
      _qrError = null;
    });
    try {
      final PaymentQrResponse response =
          await _paymentQrApi.fetchPaymentQr(user: widget.user);
      if (!mounted) return;
      setState(() {
        _qrData = response;
        _isLoadingQr = false;
      });
    } on PaymentQrApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _qrError = error.message;
        _isLoadingQr = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _qrError = 'Failed to load payment QR details.';
        _isLoadingQr = false;
      });
    }
  }

  Future<void> _copyUpiId() async {
    final String upiId = _qrData?.upiId ?? '';
    if (upiId.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: upiId));
    if (!mounted) return;
    _showSnack('UPI ID copied: $upiId');
  }

  Future<void> _saveQrCode() async {
    if (_isSavingQr) return;
    final String qrUrl = _qrData?.qrUrl ?? '';
    if (qrUrl.isEmpty) {
      _showSnack('QR image is not available.');
      return;
    }

    setState(() => _isSavingQr = true);
    try {
      final Uint8List bytes = await _paymentQrApi.downloadQrBytes(qrUrl);
      final String fileName = _resolveQrFileName(qrUrl);
      final String mimeType = fileName.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';

      final bool saved;
      if (widget.saveImageToGalleryOverride != null) {
        saved = await widget.saveImageToGalleryOverride!(bytes, fileName);
      } else {
        final bool? result = await _galleryChannel.invokeMethod<bool>(
          'saveImageToGallery',
          <String, dynamic>{
            'bytes': bytes,
            'fileName': fileName,
            'mimeType': mimeType,
          },
        );
        saved = result == true;
      }

      if (!mounted) return;
      _showSnack(
        saved
            ? 'QR code saved to gallery'
            : 'Unable to save QR code to gallery.',
      );
    } on PaymentQrApiException catch (error) {
      debugPrint('[MakePaymentScreen] QR download error: ${error.message}');
      if (!mounted) return;
      _showSnack(error.message);
    } on MissingPluginException catch (error) {
      debugPrint('[MakePaymentScreen] Gallery channel unavailable: $error');
      if (!mounted) return;
      _showSnack('Please stop & rebuild the app to enable gallery saving.');
    } on PlatformException catch (error) {
      debugPrint(
        '[MakePaymentScreen] Gallery PlatformException: ${error.code} ${error.message}',
      );
      if (!mounted) return;
      _showSnack(error.message ?? 'Unable to save QR code to gallery.');
    } catch (error) {
      debugPrint('[MakePaymentScreen] Save QR error: $error');
      if (!mounted) return;
      _showSnack('Unable to save QR code to gallery.');
    } finally {
      if (mounted) {
        setState(() => _isSavingQr = false);
      }
    }
  }

  String _resolveQrFileName(String qrUrl) {
    final Uri? uri = Uri.tryParse(qrUrl);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      final String last = uri.pathSegments.last.trim();
      if (last.isNotEmpty && last.contains('.')) {
        return last;
      }
    }
    return 'society_qr_${DateTime.now().millisecondsSinceEpoch}.jpg';
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: kLoginFontFamily),
        ),
        backgroundColor: kAppPrimaryColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openSubmitProof() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => SubmitPaymentProofScreen(
          scheme: widget.scheme,
          user: widget.user,
          receiptId: widget.receiptId,
          ledId: widget.ledId,
          receiptsApi: widget.receiptsApi,
          paymentProofApi: widget.paymentProofApi,
          pickImageOverride: widget.pickImageOverride,
          pickImageBytesOverride: widget.pickImageBytesOverride,
        ),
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
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: kAppPrimaryColor,
            foregroundColor: Colors.white,
            elevation: 0,
            titleSpacing: 4,
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded, size: 22),
              tooltip: 'Back',
            ),
            title: const Text(
              'Make a payment',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          body: RefreshIndicator(
            color: kAppPrimaryColor,
            onRefresh: _loadPaymentQr,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: kSchemeBadgeLimeColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.scheme.dropdownTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: kAppPrimaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildQrCard(),
                  if (_qrData != null && _qrData!.hasBankDetails) ...[
                    const SizedBox(height: 12),
                    _buildBankTransferCard(_qrData!),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'After you pay',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 9),
                  const _PaymentStepRow(
                    number: '1',
                    text: 'Take a screenshot of your successful payment.',
                  ),
                  const SizedBox(height: 8),
                  const _PaymentStepRow(
                    number: '2',
                    text: 'Upload it in Payment Proof and submit.',
                  ),
                  const SizedBox(height: 8),
                  const _PaymentStepRow(
                    number: '3',
                    text: "We'll confirm once your payment is verified.",
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 42,
                    child: OutlinedButton(
                      onPressed: _openSubmitProof,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF111827),
                        side: const BorderSide(
                          color: kAppPrimaryColor,
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: kLoginFontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Submit payment proof'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQrCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAppPrimaryColor, width: 1.0),
      ),
      child: _buildQrCardBody(),
    );
  }

  Widget _buildQrCardBody() {
    if (_isLoadingQr) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: kAppPrimaryColor),
            SizedBox(height: 12),
            Text(
              'Loading payment QR...',
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFF4B5563),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (_qrError != null || _qrData == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.qr_code_2_rounded,
              size: 36,
              color: Color(0xFF6B7280),
            ),
            const SizedBox(height: 8),
            Text(
              _qrError ?? 'Unable to load payment QR details.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF4B5563),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _loadPaymentQr,
              style: ElevatedButton.styleFrom(
                backgroundColor: kAppPrimaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final PaymentQrResponse qrData = _qrData!;

    return Column(
      children: [
        const Text(
          'Scan QR to pay',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Use any UPI app to scan this code.',
          style: TextStyle(
            fontSize: 11.5,
            color: Color(0xFF6B7280),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: 148,
          height: 148,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5EAE8)),
          ),
          child: qrData.qrUrl.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    qrData.qrUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (
                      BuildContext context,
                      Widget child,
                      ImageChunkEvent? loadingProgress,
                    ) {
                      if (loadingProgress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: kAppPrimaryColor,
                        ),
                      );
                    },
                    errorBuilder: (
                      BuildContext context,
                      Object error,
                      StackTrace? stackTrace,
                    ) {
                      return const Center(
                        child: Icon(
                          Icons.qr_code_2_rounded,
                          size: 56,
                          color: kAppPrimaryColor,
                        ),
                      );
                    },
                  ),
                )
              : const Center(
                  child: Icon(
                    Icons.qr_code_2_rounded,
                    size: 56,
                    color: Color(0xFF9CA3AF),
                  ),
                ),
        ),
        const SizedBox(height: 12),
        if (qrData.upiId.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: kSchemeSageSurfaceColor,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: [
                const Text(
                  'UPI ID',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
                Container(
                  height: 14,
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: kSchemeSageBorderColor,
                ),
                Expanded(
                  child: Text(
                    qrData.upiId,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF374151),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _copyUpiId,
                  child: const Text(
                    'Copy',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: kAppPrimaryColor,
                      decoration: TextDecoration.underline,
                      decorationColor: kAppPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          width: double.infinity,
          height: 40,
          child: ElevatedButton(
            onPressed: _isSavingQr ? null : _saveQrCode,
            style: ElevatedButton.styleFrom(
              backgroundColor: kAppPrimaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
              textStyle: const TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(_isSavingQr ? 'Saving...' : 'Save QR code'),
          ),
        ),
      ],
    );
  }

  Widget _buildBankTransferCard(PaymentQrResponse qrData) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAppPrimaryColor, width: 1.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(
          children: [
            InkWell(
              onTap: () {
                setState(() => _bankDetailsExpanded = !_bankDetailsExpanded);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Bank transfer details',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                    Icon(
                      _bankDetailsExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFF111827),
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
            if (_bankDetailsExpanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 11),
                child: Column(
                  children: [
                    const Divider(height: 1, color: Color(0xFFE5EAE8)),
                    const SizedBox(height: 10),
                    if (qrData.accName.isNotEmpty)
                      _BankInfoRow(
                        label: 'Account Name',
                        value: qrData.accName,
                      ),
                    if (qrData.accNo.isNotEmpty) ...[
                      if (qrData.accName.isNotEmpty) const SizedBox(height: 6),
                      _BankInfoRow(
                        label: 'Account Number',
                        value: qrData.accNo,
                      ),
                    ],
                    if (qrData.ifsc.isNotEmpty) ...[
                      if (qrData.accName.isNotEmpty || qrData.accNo.isNotEmpty)
                        const SizedBox(height: 6),
                      _BankInfoRow(
                        label: 'IFSC Code',
                        value: qrData.ifsc,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentStepRow extends StatelessWidget {
  const _PaymentStepRow({
    required this.number,
    required this.text,
  });

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(
            color: kSchemeBadgeLimeColor,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: kAppPrimaryColor,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF1F2937),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _BankInfoRow extends StatelessWidget {
  const _BankInfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFF6B7280),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
      ],
    );
  }
}
