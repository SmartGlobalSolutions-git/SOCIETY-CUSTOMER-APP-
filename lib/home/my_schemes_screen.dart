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
import 'package:society_customer_app/home/scheme_account_details_screen.dart';
import 'package:society_customer_app/login/login.dart';

const Color kSchemeBadgeLimeColor = Color(0xFFDFF39C);
const Color kSchemeSageSurfaceColor = Color(0xFFEFF4E8);
const Color kSchemeSageBorderColor = Color(0xFFDCE4DC);
const Color kSchemePageBackgroundColor = Color(0xFFF5F7F6);

/// Filter options for the My Schemes segmented control.
enum MySchemeFilter { all, active, completed }

/// Customer's enrolled scheme account summary model.
class MySchemeAccount {
  const MySchemeAccount({
    required this.shortName,
    required this.fullName,
    required this.accountNo,
    required this.status,
    required this.planSummary,
    required this.footerText,
    required this.paidInstallments,
    required this.totalInstallments,
    required this.totalPaidAmount,
    required this.contributionLabel,
    required this.contributionAmount,
    required this.schemeTerm,
    required this.ervLabel,
    required this.ervAmount,
    required this.nextDueTitle,
    required this.nextDueDate,
    required this.nextDueAmount,
    required this.schemeBalance,
    this.installmentsText,
    this.id = 0,
    this.certNo = '',
    this.schemeCode = '',
    this.memId = '',
  });

  final int id;
  final String certNo;
  final String schemeCode;
  final String memId;
  final String shortName;
  final String fullName;
  final String accountNo;
  final String status;
  final String planSummary;
  final String? installmentsText;
  final String footerText;
  final int paidInstallments;
  final int totalInstallments;
  final String totalPaidAmount;
  final String contributionLabel;
  final String contributionAmount;
  final String schemeTerm;
  final String ervLabel;
  final String ervAmount;
  final String nextDueTitle;
  final String nextDueDate;
  final String nextDueAmount;
  final String schemeBalance;

  String get dropdownTitle => '$shortName Scheme';
  bool get isActive => status.toLowerCase() == 'active';
  bool get isCompleted => status.toLowerCase() == 'completed';
}

/// Displays the customer's enrolled schemes with All, Active, and Completed tabs.
class MySchemesScreen extends StatefulWidget {
  const MySchemesScreen({
    super.key,
    this.user,
    this.loginApi,
    this.sessionStorage,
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
  final MySchemesApi? mySchemesApi;
  final SchemeDetailsApi? schemeDetailsApi;
  final ReceiptsApi? receiptsApi;
  final PaymentQrApi? paymentQrApi;
  final PaymentProofApi? paymentProofApi;
  final MySchemeAccount? selectedScheme;

  static const List<MySchemeAccount> sampleSchemes = [
    MySchemeAccount(
      shortName: 'Akshaya',
      fullName: 'Multiple Sharing Benefit Scheme',
      accountNo: 'AKS-000142',
      status: 'Active',
      planSummary: '₹1,000 monthly',
      installmentsText: '4 of 12 installments paid',
      footerText: 'Next due 05 Jan 2027',
      paidInstallments: 4,
      totalInstallments: 12,
      totalPaidAmount: '₹4,000 paid',
      contributionLabel: 'Monthly contribution',
      contributionAmount: '₹1,000',
      schemeTerm: '12 months',
      ervLabel: 'E.R.V. at 12 months',
      ervAmount: '₹12,750',
      nextDueTitle: 'Next installment',
      nextDueDate: '05 Jan 2027',
      nextDueAmount: '₹1,000',
      schemeBalance: '20,000',
    ),
    MySchemeAccount(
      shortName: 'Aishwaryam',
      fullName: 'Children Benefit Scheme',
      accountNo: 'AIS-000086',
      status: 'Active',
      planSummary: '₹2,000 monthly',
      installmentsText: '6 of 60 installments paid',
      footerText: 'Next due 10 Jan 2027',
      paidInstallments: 6,
      totalInstallments: 60,
      totalPaidAmount: '₹12,000 paid',
      contributionLabel: 'Monthly contribution',
      contributionAmount: '₹2,000',
      schemeTerm: '60 months',
      ervLabel: 'E.R.V. at 60 months',
      ervAmount: '₹1,45,000',
      nextDueTitle: 'Next installment',
      nextDueDate: '10 Jan 2027',
      nextDueAmount: '₹2,000',
      schemeBalance: '12,000',
    ),
    MySchemeAccount(
      shortName: 'Viruksham',
      fullName: 'Fixed Sharing Benefit Scheme',
      accountNo: 'VIR-000045',
      status: 'Active',
      planSummary: '₹50,000 one-time sharing',
      footerText: 'Term ends 15 Nov 2027',
      paidInstallments: 1,
      totalInstallments: 1,
      totalPaidAmount: '₹50,000 paid',
      contributionLabel: 'One-time sharing',
      contributionAmount: '₹50,000',
      schemeTerm: '12 months',
      ervLabel: 'E.R.V. at 12 months',
      ervAmount: '₹54,800',
      nextDueTitle: 'Term maturity',
      nextDueDate: '15 Nov 2027',
      nextDueAmount: '₹54,800',
      schemeBalance: '50,000',
    ),
  ];

  @override
  State<MySchemesScreen> createState() => _MySchemesScreenState();
}

class _MySchemesScreenState extends State<MySchemesScreen> {
  static const LoginUser _emptyUser = LoginUser(
    uid: 0,
    cid: 83284898,
    ledId: 0,
    name: '',
    mobile: '',
    email: '',
    bid: '',
    route: '',
    defAcc: '',
    compName: '',
    token: '',
    deviceId: '',
  );

  MySchemeFilter _selectedFilter = MySchemeFilter.all;
  List<MySchemeAccount> _schemes = const <MySchemeAccount>[];
  bool _isLoading = false;
  String? _errorMessage;

  bool get _shouldFetchRemote =>
      widget.user != null || widget.mySchemesApi != null;

  @override
  void initState() {
    super.initState();
    if (_shouldFetchRemote) {
      _loadSchemes();
    } else {
      _schemes = MySchemesScreen.sampleSchemes;
    }
  }

  Future<void> _loadSchemes() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final MySchemesApi api = widget.mySchemesApi ?? MySchemesApi();
    final LoginUser effectiveUser = widget.user ?? _emptyUser;
    try {
      final List<MySchemeAccount> fetched = await api.fetchMySchemeAccounts(
        user: effectiveUser,
      );
      if (!mounted) return;
      setState(() {
        _schemes = fetched;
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
          _schemes = const <MySchemeAccount>[];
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
        _errorMessage = 'Failed to load your schemes.';
        _isLoading = false;
      });
    }
  }

  List<MySchemeAccount> get _filteredSchemes {
    switch (_selectedFilter) {
      case MySchemeFilter.all:
        return _schemes;
      case MySchemeFilter.active:
        return _schemes.where((MySchemeAccount s) => s.isActive).toList();
      case MySchemeFilter.completed:
        return _schemes.where((MySchemeAccount s) => s.isCompleted).toList();
    }
  }

  void _openAccountDetails(MySchemeAccount scheme) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => SchemeAccountDetailsScreen(
          scheme: scheme,
          user: widget.user,
          schemeDetailsApi: widget.schemeDetailsApi,
          receiptsApi: widget.receiptsApi,
          paymentQrApi: widget.paymentQrApi,
          paymentProofApi: widget.paymentProofApi,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final int allCount = _schemes.length;
    final int activeCount =
        _schemes.where((MySchemeAccount s) => s.isActive).length;
    final int completedCount =
        _schemes.where((MySchemeAccount s) => s.isCompleted).length;
    final List<MySchemeAccount> schemes = _filteredSchemes;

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
              'My Schemes',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: _FilterSegmentedBar(
                  selectedFilter: _selectedFilter,
                  allCount: allCount,
                  activeCount: activeCount,
                  completedCount: completedCount,
                  onSelected: (MySchemeFilter filter) {
                    setState(() => _selectedFilter = filter);
                  },
                ),
              ),
              Expanded(
                child: _buildSchemesContent(schemes),
              ),
            ],
          ),
          bottomNavigationBar: AppBottomNavBar(
            currentIndex: 1,
            user: widget.user,
            loginApi: widget.loginApi,
            sessionStorage: widget.sessionStorage,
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

  Widget _buildSchemesContent(List<MySchemeAccount> schemes) {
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
                size: 40,
                color: Color(0xFF6B7280),
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF4B5563),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _loadSchemes,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAppPrimaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (schemes.isEmpty) {
      return const Center(
        child: Text(
          'Schemes not found',
          style: TextStyle(
            fontSize: 15,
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
      itemCount: schemes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (BuildContext context, int index) {
        final MySchemeAccount scheme = schemes[index];
        return _MySchemeCard(
          scheme: scheme,
          onTap: () => _openAccountDetails(scheme),
        );
      },
    );

    if (_shouldFetchRemote) {
      return RefreshIndicator(
        color: kAppPrimaryColor,
        onRefresh: _loadSchemes,
        child: listView,
      );
    }
    return listView;
  }
}

class _FilterSegmentedBar extends StatelessWidget {
  const _FilterSegmentedBar({
    required this.selectedFilter,
    required this.allCount,
    required this.activeCount,
    required this.completedCount,
    required this.onSelected,
  });

  final MySchemeFilter selectedFilter;
  final int allCount;
  final int activeCount;
  final int completedCount;
  final ValueChanged<MySchemeFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE4E9E7)),
      ),
      child: Row(
        children: [
          _buildSegment(
            label: 'All ($allCount)',
            filter: MySchemeFilter.all,
          ),
          _buildSegment(
            label: 'Active ($activeCount)',
            filter: MySchemeFilter.active,
          ),
          _buildSegment(
            label: 'Completed ($completedCount)',
            filter: MySchemeFilter.completed,
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required String label,
    required MySchemeFilter filter,
  }) {
    final bool isSelected = selectedFilter == filter;
    return Expanded(
      child: GestureDetector(
        onTap: () => onSelected(filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? kAppPrimaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isSelected ? Colors.white : const Color(0xFF111827),
            ),
          ),
        ),
      ),
    );
  }
}

class _MySchemeCard extends StatelessWidget {
  const _MySchemeCard({
    required this.scheme,
    required this.onTap,
  });

  final MySchemeAccount scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8E5)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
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
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF111827),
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
                              borderRadius: BorderRadius.circular(9999),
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
                      const SizedBox(height: 8),
                      const Divider(height: 1, color: Color(0xFFE5EAE8)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Scheme account no.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF6B7280),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            scheme.accountNo,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Divider(height: 1, color: Color(0xFFE5EAE8)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            scheme.planSummary,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFF4B5563),
                            size: 19,
                          ),
                        ],
                      ),
                      if (scheme.installmentsText != null) ...[
                        const SizedBox(height: 8),
                        const Divider(height: 1, color: Color(0xFFE5EAE8)),
                        const SizedBox(height: 8),
                        Text(
                          scheme.installmentsText!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF374151),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  decoration: const BoxDecoration(
                    color: kSchemeSageSurfaceColor,
                    border: Border(
                      top: BorderSide(
                        color: kSchemeSageBorderColor,
                        width: 1,
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(14, 8.5, 14, 8.5),
                  child: Text(
                    scheme.footerText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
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
