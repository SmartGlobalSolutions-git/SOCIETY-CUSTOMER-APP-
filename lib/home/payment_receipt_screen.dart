import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/receipt_screen.dart';
import 'package:society_customer_app/login/login.dart';

/// Displays the full payment receipt details for a paid [ReceiptTransaction].
class PaymentReceiptScreen extends StatelessWidget {
  const PaymentReceiptScreen({
    super.key,
    required this.receipt,
    this.user,
  });

  final ReceiptTransaction receipt;
  final LoginUser? user;

  Future<void> _copyReceiptReference(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: receipt.receiptNumber));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied ${receipt.receiptNumber}',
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
          backgroundColor: kSchemePageBackgroundColor,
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
              'Payment receipt',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildReceiptCard(),
                const SizedBox(height: 14),
                SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => _copyReceiptReference(context),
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
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long_outlined, size: 17),
                        SizedBox(width: 7),
                        Text('Copy receipt reference'),
                      ],
                    ),
                  ),
                ),
                if (receipt.isDemo) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Demo receipt with sample payment details.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8E5)),
      ),
      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFE6EFE2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: kAppPrimaryColor,
              size: 20,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Payment received',
            style: TextStyle(
              fontSize: 12.5,
              color: Color(0xFF4B5563),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            receipt.amount,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            receipt.schemeFullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          const _DashedDivider(color: Color(0xFFDDE3E0)),
          const SizedBox(height: 4),
          _ReceiptDetailRow(
            label: 'Receipt number',
            value: receipt.receiptNumber,
          ),
          if (receipt.certNo.isNotEmpty) ...[
            const Divider(height: 1, color: Color(0xFFECEFF1)),
            _ReceiptDetailRow(
              label: 'Account / Cert no.',
              value: receipt.certNo,
            ),
          ],
          const Divider(height: 1, color: Color(0xFFECEFF1)),
          _ReceiptDetailRow(
            label: 'Scheme',
            value: receipt.schemeName,
          ),
          const Divider(height: 1, color: Color(0xFFECEFF1)),
          _ReceiptDetailRow(
            label: 'Shareholder ID',
            value: receipt.memberId,
          ),
          const Divider(height: 1, color: Color(0xFFECEFF1)),
          _ReceiptDetailRow(
            label: 'Payment method',
            value: receipt.paymentMethod,
          ),
          const Divider(height: 1, color: Color(0xFFECEFF1)),
          _ReceiptDetailRow(
            label: 'Payment date',
            value: receipt.date,
          ),
          const Divider(height: 1, color: Color(0xFFECEFF1)),
          _ReceiptDetailRow(
            label: 'Payment time',
            value: receipt.time,
          ),
          const SizedBox(height: 12),
          Text(
            (user?.compName.trim().isNotEmpty ?? false)
                ? user!.compName.trim().toUpperCase()
                : 'RURAL AND URBAN MULTI STATE AGRICULTURE CO-OPERATIVE SOCIETY LTD',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptDetailRow extends StatelessWidget {
  const _ReceiptDetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double dashWidth = 4;
        const double dashSpace = 4;
        final int dashCount =
            (constraints.maxWidth / (dashWidth + dashSpace)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List<Widget>.generate(
            dashCount,
            (_) => SizedBox(
              width: dashWidth,
              height: 1,
              child: DecoratedBox(decoration: BoxDecoration(color: color)),
            ),
          ),
        );
      },
    );
  }
}
