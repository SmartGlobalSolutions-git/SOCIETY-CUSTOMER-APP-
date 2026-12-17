import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/api_service/scheme_details_api.dart';
import 'package:society_customer_app/api_service/statement_api.dart';
import 'package:society_customer_app/home/make_payment_screen.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/receipt_screen.dart';
import 'package:society_customer_app/home/statement_screen.dart';
import 'package:society_customer_app/login/login.dart';

class SchemeAccountDetailsScreen extends StatefulWidget {
  const SchemeAccountDetailsScreen({
    super.key,
    required this.scheme,
    this.user,
    this.schemeDetailsApi,
    this.receiptsApi,
    this.paymentQrApi,
    this.paymentProofApi,
    this.statementApi,
  });

  final MySchemeAccount scheme;
  final LoginUser? user;
  final SchemeDetailsApi? schemeDetailsApi;
  final ReceiptsApi? receiptsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;
  final StatementApi? statementApi;

  @override
  State<SchemeAccountDetailsScreen> createState() =>
      _SchemeAccountDetailsScreenState();
}

class _SchemeAccountDetailsScreenState
    extends State<SchemeAccountDetailsScreen> {
  SchemeAccountDetailsResponse? _details;
  bool _isLoading = false;
  String? _errorMessage;

  bool get _shouldFetchRemote =>
      widget.scheme.id > 0 &&
      (widget.schemeDetailsApi != null || widget.user != null);

  @override
  void initState() {
    super.initState();
    if (_shouldFetchRemote) {
      _loadDetails();
    }
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final SchemeDetailsApi api = widget.schemeDetailsApi ?? SchemeDetailsApi();
    try {
      final SchemeAccountDetailsResponse response = await api.fetchDetails(
        schemeId: widget.scheme.id,
        user: widget.user,
      );
      if (!mounted) return;
      setState(() {
        _details = response;
        _isLoading = false;
      });
    } on SchemeDetailsApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load scheme details.';
        _isLoading = false;
      });
    }
  }

  MySchemeAccount get _effectiveScheme {
    final SchemeAccountDetailsResponse? details = _details;
    if (details == null) return widget.scheme;

    final int paidCount = details.paidCount;
    final int totalCount = details.totalCount > 0
        ? details.totalCount
        : widget.scheme.totalInstallments;
    final String accountNo =
        details.certNo.isNotEmpty ? details.certNo : widget.scheme.accountNo;

    final double? perInstallment = double.tryParse(
      widget.scheme.contributionAmount.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    final String totalPaidAmount = perInstallment != null && perInstallment > 0
        ? CustomerSchemeItem.formatRupees(perInstallment * paidCount)
        : widget.scheme.totalPaidAmount;

    final SchemeNextDue? nextDue = details.nextDue;
    final String nextDueTitle = details.errorMsg.isNotEmpty
        ? details.errorMsg
        : widget.scheme.nextDueTitle;
    final String nextDueDate =
        nextDue != null && nextDue.date.isNotEmpty
            ? CustomerSchemeItem.formatDate(nextDue.date)
            : widget.scheme.nextDueDate;
    final double dueAmt = nextDue != null
        ? (nextDue.balance > 0 ? nextDue.balance : nextDue.amount)
        : 0;
    final String nextDueAmount = nextDue != null
        ? CustomerSchemeItem.formatRupees(dueAmt)
        : widget.scheme.nextDueAmount;
    final String balanceAmount =
        CustomerSchemeItem.formatRupees(details.balanceAmount);
    final bool isCompleted = details.pendingCount == 0 && details.paidCount > 0;

    return MySchemeAccount(
      id: details.id > 0 ? details.id : widget.scheme.id,
      certNo: details.certNo.isNotEmpty ? details.certNo : widget.scheme.certNo,
      schemeCode: details.schemeCode.isNotEmpty
          ? details.schemeCode
          : widget.scheme.schemeCode,
      memId: widget.scheme.memId,
      shortName: widget.scheme.shortName,
      fullName: widget.scheme.fullName,
      accountNo: accountNo,
      status: isCompleted ? 'Completed' : widget.scheme.status,
      planSummary: widget.scheme.planSummary,
      installmentsText: widget.scheme.installmentsText,
      footerText: widget.scheme.footerText,
      paidInstallments: paidCount,
      totalInstallments: totalCount,
      totalPaidAmount: totalPaidAmount,
      contributionLabel: widget.scheme.contributionLabel,
      contributionAmount: widget.scheme.contributionAmount,
      schemeTerm: widget.scheme.schemeTerm,
      ervLabel: widget.scheme.ervLabel,
      ervAmount: widget.scheme.ervAmount,
      nextDueTitle: nextDueTitle,
      nextDueDate: nextDueDate,
      nextDueAmount: nextDueAmount,
      schemeBalance: balanceAmount,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final MySchemeAccount scheme = _effectiveScheme;
    final double progress = scheme.totalInstallments > 0
        ? (scheme.paidInstallments / scheme.totalInstallments).clamp(0.0, 1.0)
        : 0.0;

    final Widget scrollContent = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isLoading) ...[
            const ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(4)),
              child: LinearProgressIndicator(
                minHeight: 3,
                color: kAppPrimaryColor,
                backgroundColor: Color(0xFFE0E5E2),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_errorMessage != null) ...[
            _buildErrorBanner(_errorMessage!),
            const SizedBox(height: 10),
          ],
          _buildHeroCard(scheme),
          const SizedBox(height: 14),
          _buildAccountDetailsCard(scheme),
          const SizedBox(height: 12),
          _buildSchemeDurationCard(scheme, progress),
          const SizedBox(height: 12),
          _buildQuickActionButtons(context, scheme),
          const SizedBox(height: 12),
          _buildNextInstallmentCard(scheme),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => MakePaymentScreen(
                      scheme: scheme,
                      user: widget.user,
                      receiptsApi: widget.receiptsApi,
                      paymentQrApi: widget.paymentQrApi,
                      paymentProofApi: widget.paymentProofApi,
                    ),
                  ),
                );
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
              child: const Text('Pay installment'),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => ReceiptScreen(
                      scheme: scheme,
                      user: widget.user,
                      receiptsApi: widget.receiptsApi,
                    ),
                  ),
                );
              },
              style: TextButton.styleFrom(
                foregroundColor: kAppPrimaryColor,
              ),
              child: const Text(
                'View receipt history',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );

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
              'Scheme Account Details',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: _shouldFetchRemote
              ? RefreshIndicator(
                  color: kAppPrimaryColor,
                  onRefresh: _loadDetails,
                  child: scrollContent,
                )
              : scrollContent,
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: Color(0xFF92400E),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF92400E),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: _loadDetails,
            style: TextButton.styleFrom(
              foregroundColor: kAppPrimaryColor,
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text(
              'Retry',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(MySchemeAccount scheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: kAppPrimaryColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  scheme.shortName,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: scheme.isActive
                      ? kSchemeBadgeLimeColor
                      : const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  scheme.status,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            scheme.fullName,
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.88),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.16),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Scheme account no.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                scheme.accountNo,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _ordinal(int number) {
    if (number <= 0) return '0th';
    final int mod100 = number % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${number}th';
    switch (number % 10) {
      case 1:
        return '${number}st';
      case 2:
        return '${number}nd';
      case 3:
        return '${number}rd';
      default:
        return '${number}th';
    }
  }

  List<int> _durationMilestones(int total) {
    if (total <= 1) return <int>[1];
    if (total < 5) {
      return List<int>.generate(total, (int i) => i + 1);
    }
    return <int>[
      1,
      (total * 0.25).round().clamp(2, total - 1),
      (total * 0.5).round().clamp(2, total - 1),
      (total * 0.75).round().clamp(2, total - 1),
      total,
    ];
  }

  Widget _buildSchemeDurationCard(MySchemeAccount scheme, double progress) {
    final int paid = scheme.paidInstallments;
    final int total = scheme.totalInstallments > 0 ? scheme.totalInstallments : 12;
    final int remaining = _details?.pendingCount ?? (total - paid).clamp(0, total);
    final List<int> milestones = _durationMilestones(total);
    const Color activeGreen = Color(0xFF009B63);
    const Color mutedGrey = Color(0xFF9CA3AF);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6ECE9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Scheme Duration',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
              RichText(
                text: TextSpan(
                  style: const TextStyle(fontFamily: kLoginFontFamily),
                  children: [
                    TextSpan(
                      text: '$paid',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),
                    TextSpan(
                      text: ' / $total Months',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: mutedGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double barWidth = constraints.maxWidth;
              const double badgeWidth = 40;
              final double clampedProgress = progress.clamp(0.0, 1.0);
              final double badgeLeft =
                  (barWidth * clampedProgress - badgeWidth / 2)
                      .clamp(0.0, (barWidth - badgeWidth).clamp(0.0, barWidth));

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 36,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            height: 6.5,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2F4),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: clampedProgress,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: activeGreen,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: badgeLeft,
                          top: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                constraints: const BoxConstraints(
                                  minWidth: badgeWidth,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: activeGreen,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  _ordinal(paid),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              CustomPaint(
                                size: const Size(10, 5),
                                painter: _PointerTrianglePainter(
                                  color: activeGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: milestones.map((int milestone) {
                      final bool reached = paid >= milestone;
                      return Column(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: reached
                                  ? activeGreen
                                  : const Color(0xFFD1D5DB),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$milestone',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  reached ? FontWeight.w700 : FontWeight.w500,
                              color: reached ? activeGreen : mutedGrey,
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: activeGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Completed: $paid',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD1D5DB),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Remaining: $remaining',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButtons(
    BuildContext context,
    MySchemeAccount scheme,
  ) {
    return Row(
      children: [
        Expanded(
          child: _SchemeQuickActionButton(
            icon: Icons.description_rounded,
            label: 'Scheme\nStatement',
            backgroundColor: const Color(0xFF4353A3),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => StatementScreen(
                    scheme: scheme,
                    user: widget.user,
                    statementApi: widget.statementApi,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SchemeQuickActionButton(
            icon: Icons.menu_book_rounded,
            label: 'Passbook',
            backgroundColor: const Color(0xFF7CB827),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Passbook will be available soon.'),
                  behavior: SnackBarBehavior.floating,
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAccountDetailsCard(MySchemeAccount scheme) {
    final SchemeAccountDetailsResponse? details = _details;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Account details',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF6F3),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD6E4DE)),
          ),
          child: Column(
            children: [
              _DetailRow(
                label: scheme.contributionLabel,
                value: scheme.contributionAmount,
              ),
              const Divider(height: 1, color: Color(0xFFE5EAE8)),
              _DetailRow(
                label: 'Scheme term',
                value: scheme.schemeTerm,
              ),
              const Divider(height: 1, color: Color(0xFFE5EAE8)),
              _DetailRow(
                label: scheme.ervLabel,
                value: scheme.ervAmount,
              ),
              if (details != null) ...[
                const Divider(height: 1, color: Color(0xFFE5EAE8)),
                _DetailRow(
                  label: 'Balance amount',
                  value: scheme.schemeBalance,
                ),
                const Divider(height: 1, color: Color(0xFFE5EAE8)),
                _DetailRow(
                  label: 'Pending installments',
                  value: '${details.pendingCount}',
                ),
                const Divider(height: 1, color: Color(0xFFE5EAE8)),
                _DetailRow(
                  label: 'Overdue installments',
                  value: '${details.overdueCount}',
                  valueColor: details.overdueCount > 0
                      ? const Color(0xFF92400E)
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNextInstallmentCard(MySchemeAccount scheme) {
    final bool isOverdue = _details?.nextDue?.isOverdue == true;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: kSchemeSageSurfaceColor,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  scheme.nextDueTitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              if (isOverdue)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Overdue',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 15,
                color: kAppPrimaryColor,
              ),
              const SizedBox(width: 8),
              Text(
                scheme.nextDueDate,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
              Container(
                height: 14,
                width: 1,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: const Color(0xFFD0D8CD),
              ),
              Text(
                scheme.nextDueAmount,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF4B5563),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? const Color(0xFF111827),
            ),
          ),
        ],
      ),
    );
  }
}

class _SchemeQuickActionButton extends StatelessWidget {
  const _SchemeQuickActionButton({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(10),
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: kLoginFontFamily,
                    fontSize: 12.5,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PointerTrianglePainter extends CustomPainter {
  const _PointerTrianglePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color;
    final Path path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_PointerTrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}
