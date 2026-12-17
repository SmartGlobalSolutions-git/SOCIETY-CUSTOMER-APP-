import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/api_service/scheme_details_api.dart';
import 'package:society_customer_app/api_service/session_storage.dart';
import 'package:society_customer_app/home/app_bottom_nav_bar.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/payment_receipt_screen.dart';
import 'package:society_customer_app/login/login.dart';

/// Filter options for the Receipt history screen.
enum ReceiptFilter { all, paid, pending }

/// Represents a paid or pending scheme payment transaction.
class ReceiptTransaction {
  const ReceiptTransaction({
    required this.schemeName,
    required this.schemeFullName,
    required this.date,
    required this.time,
    required this.amount,
    required this.isPaid,
    required this.receiptNumber,
    required this.memberId,
    required this.paymentMethod,
    this.id = 0,
    this.certNo = '',
    this.isDemo = true,
  });

  final int id;
  final String schemeName;
  final String schemeFullName;
  final String date;
  final String time;
  final String amount;
  final bool isPaid;
  final String receiptNumber;
  final String memberId;
  final String paymentMethod;
  final String certNo;
  final bool isDemo;
}

/// Displays payment activity and receipt history with All, Paid, and Pending filters.
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({
    super.key,
    this.schemeId,
    this.scheme,
    this.user,
    this.loginApi,
    this.sessionStorage,
    this.receiptsApi,
    this.mySchemesApi,
    this.schemeDetailsApi,
    this.paymentQrApi,
    this.paymentProofApi,
  });

  final int? schemeId;
  final MySchemeAccount? scheme;
  final LoginUser? user;
  final LoginApi? loginApi;
  final SessionStorage? sessionStorage;
  final ReceiptsApi? receiptsApi;
  final MySchemesApi? mySchemesApi;
  final SchemeDetailsApi? schemeDetailsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;

  static const List<ReceiptTransaction> sampleTransactions = [
    ReceiptTransaction(
      schemeName: 'Akshaya',
      schemeFullName: 'Multiple Sharing Benefit Scheme',
      date: '07 Dec 2026',
      time: '10:42 AM IST',
      amount: '₹1,000',
      isPaid: true,
      receiptNumber: 'DEMO-0126',
      memberId: 'DEMO-M0142',
      paymentMethod: 'UPI',
    ),
    ReceiptTransaction(
      schemeName: 'Surabhi',
      schemeFullName: 'Daily Sharing Benefit Scheme',
      date: '06 Dec 2026',
      time: '09:15 AM IST',
      amount: '₹100',
      isPaid: true,
      receiptNumber: 'DEMO-0125',
      memberId: 'DEMO-M0142',
      paymentMethod: 'UPI',
    ),
    ReceiptTransaction(
      schemeName: 'Ayush',
      schemeFullName: 'Monthly Pension Benefit Scheme',
      date: '05 Dec 2026',
      time: '04:30 PM IST',
      amount: '₹2,000',
      isPaid: false,
      receiptNumber: 'PEND-0124',
      memberId: 'DEMO-M0142',
      paymentMethod: 'UPI',
    ),
    ReceiptTransaction(
      schemeName: 'Aishwaryam',
      schemeFullName: 'Children Benefit Scheme',
      date: '01 Dec 2026',
      time: '11:20 AM IST',
      amount: '₹1,000',
      isPaid: true,
      receiptNumber: 'DEMO-0123',
      memberId: 'DEMO-M0142',
      paymentMethod: 'Cash',
    ),
  ];

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  ReceiptFilter _selectedFilter = ReceiptFilter.all;
  List<ReceiptTransaction> _transactions = const <ReceiptTransaction>[];
  double? _totalAmount;
  bool _isLoading = false;
  String? _errorMessage;

  int get _targetSchemeId => widget.scheme?.id ?? widget.schemeId ?? 0;

  bool get _shouldFetchRemote =>
      widget.receiptsApi != null || _targetSchemeId > 0 || widget.user != null;

  @override
  void initState() {
    super.initState();
    if (_shouldFetchRemote) {
      _loadReceipts();
    } else {
      _transactions = ReceiptScreen.sampleTransactions;
    }
  }

  Future<void> _loadReceipts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final ReceiptsApi receiptsApi = widget.receiptsApi ?? ReceiptsApi();
    try {
      final List<ReceiptTransaction> loaded = <ReceiptTransaction>[];
      double sumAmount = 0;

      if (_targetSchemeId > 0 || widget.user == null) {
        final SchemeReceiptsResponse res = await receiptsApi.fetchSchemeReceipts(
          schemeId: _targetSchemeId,
          user: widget.user,
        );
        sumAmount += res.totalAmount;
        for (final SchemeReceiptItem item in res.receipts) {
          loaded.add(
            item.toReceiptTransaction(
              schemeCode: res.schemeCode,
              certNo: res.certNo,
              scheme: widget.scheme,
              user: widget.user,
            ),
          );
        }
      } else {
        final MySchemesApi schemesApi = widget.mySchemesApi ?? MySchemesApi();
        final List<MySchemeAccount> schemes =
            await schemesApi.fetchMySchemeAccounts(user: widget.user!);
        for (final MySchemeAccount enrolled in schemes) {
          if (enrolled.id <= 0) continue;
          final SchemeReceiptsResponse res =
              await receiptsApi.fetchSchemeReceipts(
            schemeId: enrolled.id,
            user: widget.user,
          );
          sumAmount += res.totalAmount;
          for (final SchemeReceiptItem item in res.receipts) {
            loaded.add(
              item.toReceiptTransaction(
                schemeCode: res.schemeCode,
                certNo: res.certNo,
                scheme: enrolled,
                user: widget.user,
              ),
            );
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _transactions = loaded;
        _totalAmount = sumAmount;
        _isLoading = false;
      });
    } on ReceiptsApiException catch (error) {
      if (!mounted) return;
      final String lower = error.message.toLowerCase();
      if (lower.contains('account not found') ||
          lower.contains('member not found') ||
          lower.contains('receipt not found') ||
          lower.contains('receipts not found') ||
          lower.contains('no receipts found')) {
        setState(() {
          _transactions = const <ReceiptTransaction>[];
          _totalAmount = 0;
          _errorMessage = null;
          _isLoading = false;
        });
        return;
      }
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    } on MySchemesApiException catch (error) {
      if (!mounted) return;
      final String lower = error.message.toLowerCase();
      if (lower.contains('account not found') ||
          lower.contains('member not found') ||
          lower.contains('schemes not found') ||
          lower.contains('no schemes found')) {
        setState(() {
          _transactions = const <ReceiptTransaction>[];
          _totalAmount = 0;
          _errorMessage = null;
          _isLoading = false;
        });
        return;
      }
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load receipts.';
        _isLoading = false;
      });
    }
  }

  List<ReceiptTransaction> get _filteredTransactions {
    switch (_selectedFilter) {
      case ReceiptFilter.all:
        return _transactions;
      case ReceiptFilter.paid:
        return _transactions.where((ReceiptTransaction t) => t.isPaid).toList();
      case ReceiptFilter.pending:
        return _transactions
            .where((ReceiptTransaction t) => !t.isPaid)
            .toList();
    }
  }

  void _onTransactionTap(ReceiptTransaction transaction) {
    if (!transaction.isPaid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Receipt is available once payment is completed.',
            style: TextStyle(fontFamily: kLoginFontFamily),
          ),
          backgroundColor: kAppPrimaryColor,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => PaymentReceiptScreen(
          receipt: transaction,
          user: widget.user,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final List<ReceiptTransaction> transactions = _filteredTransactions;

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
              'Receipt',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: _buildHeroCard(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: _buildFilterChips(),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _buildReceiptsContent(transactions),
              ),
            ],
          ),
          bottomNavigationBar: AppBottomNavBar(
            currentIndex: 2,
            user: widget.user,
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
            mySchemesApi: widget.mySchemesApi,
            schemeDetailsApi: widget.schemeDetailsApi,
            receiptsApi: widget.receiptsApi,
            paymentQrApi: widget.paymentQrApi,
            paymentProofApi: widget.paymentProofApi,
            selectedScheme: widget.scheme,
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptsContent(List<ReceiptTransaction> transactions) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kAppPrimaryColor),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 38,
                color: Color(0xFF6B7280),
              ),
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF4B5563),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadReceipts,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAppPrimaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (transactions.isEmpty) {
      final String emptyLabel = DemoAccountHelper.isDemoUser(widget.user)
          ? 'No receipts found'
          : 'Receipt not found';
      return Center(
        child: Text(
          emptyLabel,
          style: const TextStyle(
            fontSize: 13.5,
            color: Color(0xFF6B7280),
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    final Widget listView = ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        14,
        0,
        14,
        kFloatingNavBottomClearance,
      ),
      itemCount: transactions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 9),
      itemBuilder: (BuildContext context, int index) {
        final ReceiptTransaction item = transactions[index];
        return _ReceiptListCard(
          transaction: item,
          onTap: () => _onTransactionTap(item),
        );
      },
    );

    if (_shouldFetchRemote) {
      return RefreshIndicator(
        color: kAppPrimaryColor,
        onRefresh: _loadReceipts,
        child: listView,
      );
    }
    return listView;
  }

  Widget _buildHeroCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        color: kAppPrimaryColor,
        child: Stack(
          children: [
            Positioned(
              right: -34,
              bottom: -58,
              child: IgnorePointer(
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: kAppPrimaryLightColor.withValues(alpha: 0.65),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Payment activity',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: kSchemeBadgeLimeColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Receipt history',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _totalAmount != null
                        ? '${_transactions.length} receipt${_transactions.length == 1 ? '' : 's'} · Total ${CustomerSchemeItem.formatRupees(_totalAmount!)}'
                        : 'Select a paid transaction to view its receipt.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.86),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return Row(
      children: [
        _buildFilterChip(label: 'All', filter: ReceiptFilter.all),
        const SizedBox(width: 8),
        _buildFilterChip(label: 'Paid', filter: ReceiptFilter.paid),
        const SizedBox(width: 8),
        _buildFilterChip(label: 'Pending', filter: ReceiptFilter.pending),
      ],
    );
  }

  Widget _buildFilterChip({
    required String label,
    required ReceiptFilter filter,
  }) {
    final bool isSelected = _selectedFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? kAppPrimaryColor : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? kAppPrimaryColor : kSchemeSageBorderColor,
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : const Color(0xFF111827),
          ),
        ),
      ),
    );
  }
}

class _ReceiptListCard extends StatelessWidget {
  const _ReceiptListCard({
    required this.transaction,
    required this.onTap,
  });

  final ReceiptTransaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isPaid = transaction.isPaid;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8E5)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isPaid
                        ? const Color(0xFFE6EFE2)
                        : const Color(0xFFFAF0BE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isPaid
                        ? Icons.north_east_rounded
                        : Icons.access_time_rounded,
                    color: isPaid
                        ? kAppPrimaryColor
                        : const Color(0xFF8C5300),
                    size: 17,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.schemeName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        transaction.date,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF6B7280),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      transaction.amount,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPaid ? 'Paid · Receipt' : 'Pending',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isPaid
                            ? kAppPrimaryColor
                            : const Color(0xFF9A5B13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
