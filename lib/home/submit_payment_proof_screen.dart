import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/receipt_screen.dart';
import 'package:society_customer_app/login/login.dart';

/// Allows uploading or replacing a UPI payment screenshot and submitting it via `type: 2536`.
class SubmitPaymentProofScreen extends StatefulWidget {
  const SubmitPaymentProofScreen({
    super.key,
    required this.scheme,
    this.user,
    this.receiptId,
    this.ledId,
    this.receiptsApi,
    this.paymentProofApi,
    this.pickImageOverride,
    this.pickImageBytesOverride,
  });

  final MySchemeAccount scheme;
  final LoginUser? user;
  final int? receiptId;
  final int? ledId;
  final ReceiptsApi? receiptsApi;
  final PaymentProofApi? paymentProofApi;
  final Future<String?> Function()? pickImageOverride;
  final Future<Uint8List?> Function()? pickImageBytesOverride;

  @override
  State<SubmitPaymentProofScreen> createState() =>
      _SubmitPaymentProofScreenState();
}

class _SubmitPaymentProofScreenState extends State<SubmitPaymentProofScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  String? _selectedFileName;
  Uint8List? _selectedImageBytes;
  String? _uploadError;
  bool _isPicking = false;
  bool _isSubmitting = false;

  Future<void> _pickScreenshot() async {
    if (_isPicking || _isSubmitting) return;
    setState(() {
      _isPicking = true;
      _uploadError = null;
    });

    try {
      String? fileName;
      Uint8List? bytes;
      if (widget.pickImageOverride != null) {
        fileName = await widget.pickImageOverride!();
        if (fileName != null && fileName.trim().isNotEmpty) {
          bytes = widget.pickImageBytesOverride != null
              ? await widget.pickImageBytesOverride!()
              : Uint8List.fromList(<int>[1, 2, 3, 4]);
        }
      } else {
        final XFile? picked = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (picked != null) {
          fileName = _extractFileName(picked.name.isNotEmpty
              ? picked.name
              : picked.path);
          bytes = await picked.readAsBytes();
        }
      }

      if (!mounted) return;
      setState(() {
        _isPicking = false;
        if (fileName != null &&
            fileName.trim().isNotEmpty &&
            bytes != null &&
            bytes.isNotEmpty) {
          _selectedFileName = fileName.trim();
          _selectedImageBytes = bytes;
          _uploadError = null;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPicking = false;
        _uploadError = 'Unable to pick image. Please try again.';
      });
    }
  }

  String _extractFileName(String pathOrName) {
    final List<String> parts = pathOrName.split(RegExp(r'[/\\]'));
    return parts.isNotEmpty ? parts.last : pathOrName;
  }

  Future<({int id, int ledId})> _resolveUploadIds() async {
    int targetId = widget.receiptId ?? 0;
    int targetLedId = widget.ledId ??
        ((widget.user?.ledId ?? 0) > 0
            ? widget.user!.ledId
            : (widget.user?.uid ?? 0));

    if (targetId <= 0 &&
        widget.scheme.id > 0 &&
        (widget.receiptsApi != null || widget.user != null)) {
      try {
        final ReceiptsApi receiptsApi = widget.receiptsApi ?? ReceiptsApi();
        final SchemeReceiptsResponse res =
            await receiptsApi.fetchSchemeReceipts(
          schemeId: widget.scheme.id,
          user: widget.user,
        );
        if (res.receipts.isNotEmpty) {
          final SchemeReceiptItem latest = res.receipts.first;
          if (latest.id > 0) {
            targetId = latest.id;
          }
          final int parsedLedId = int.tryParse(latest.ledId) ?? 0;
          if (targetLedId <= 0 && parsedLedId > 0) {
            targetLedId = parsedLedId;
          }
        }
      } catch (_) {
        // Fall back to scheme id if receipts lookup fails.
      }
    }

    if (targetId <= 0) {
      targetId = widget.scheme.id;
    }

    return (id: targetId, ledId: targetLedId);
  }

  Future<void> _onSubmitProofPressed() async {
    if (_isSubmitting) return;
    if (_selectedFileName == null || _selectedImageBytes == null) {
      setState(() {
        _uploadError = 'Please upload your payment screenshot first.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _uploadError = null;
    });

    try {
      final ({int id, int ledId}) ids = await _resolveUploadIds();
      final PaymentProofApi api = widget.paymentProofApi ?? PaymentProofApi();
      await api.uploadProof(
        id: ids.id,
        ledId: ids.ledId,
        imageBytes: _selectedImageBytes!,
        fileName: _selectedFileName!,
        user: widget.user,
      );
    } on PaymentProofApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _uploadError = error.message;
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _uploadError = 'Failed to upload payment proof. Please try again.';
      });
      return;
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return _PaymentProofSubmittedDialog(
          onViewHistory: () {
            Navigator.of(dialogContext).pop();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => ReceiptScreen(
                  scheme: widget.scheme,
                  user: widget.user,
                  receiptsApi: widget.receiptsApi,
                ),
              ),
            );
          },
          onDone: () {
            Navigator.of(dialogContext).pop();
            // Return to SchemeAccountDetailsScreen.
            Navigator.of(context)
              ..pop()
              ..pop();
          },
        );
      },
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
              'Submit payment proof',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: kSchemeBadgeLimeColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.scheme.dropdownTitle,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: kAppPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'UPI payment',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: kAppPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Upload payment screenshot',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Add the screenshot from your UPI app after paying.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF4B5563),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                _buildUploadSection(),
                if (_uploadError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _uploadError!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: kSchemeSageSurfaceColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 17,
                        color: kAppPrimaryColor,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "We'll confirm once your payment is verified.",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _onSubmitProofPressed,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kAppPrimaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: kLoginFontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(
                      _isSubmitting
                          ? 'Submitting...'
                          : 'Submit for verification',
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) => ReceiptScreen(
                            scheme: widget.scheme,
                            user: widget.user,
                            receiptsApi: widget.receiptsApi,
                          ),
                        ),
                      );
                    },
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
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('View payment history'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUploadSection() {
    if (_selectedFileName == null) {
      return Material(
        color: const Color(0xFFF6FAF9),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: _pickScreenshot,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _uploadError != null
                    ? const Color(0xFFB91C1C)
                    : kAppPrimaryColor.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.add_photo_alternate_outlined,
                  color: kAppPrimaryColor,
                  size: 19,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Tap to upload screenshot',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF374151),
                    ),
                  ),
                ),
                Text(
                  _isPicking ? 'Opening...' : 'Upload',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: kAppPrimaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFDDE3E0)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.description_outlined,
            color: kAppPrimaryColor,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _selectedFileName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF111827),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _pickScreenshot,
            child: Text(
              _isPicking ? 'Opening...' : 'Replace',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111827),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentProofSubmittedDialog extends StatelessWidget {
  const _PaymentProofSubmittedDialog({
    required this.onViewHistory,
    required this.onDone,
  });

  final VoidCallback onViewHistory;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        textTheme: baseTheme.textTheme.apply(fontFamily: kLoginFontFamily),
      ),
      child: Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  color: Color(0xFFFAF1C2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.fact_check_outlined,
                  color: kAppPrimaryColor,
                  size: 27,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Payment proof submitted',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 9),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3DE91),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 15,
                      color: Color(0xFF111827),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Pending verification',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'The Society has received your payment screenshot. '
                'You can track its status in Payment History.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF374151),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                height: 41,
                child: ElevatedButton(
                  onPressed: onViewHistory,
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
                  child: const Text('View payment history'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 41,
                child: OutlinedButton(
                  onPressed: onDone,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: kAppPrimaryColor,
                    side: const BorderSide(
                      color: kAppPrimaryColor,
                      width: 1.2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: kLoginFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
