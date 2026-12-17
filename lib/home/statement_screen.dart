import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/statement_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/login/login.dart';

/// Represents a single ledger entry in a scheme statement.
class StatementLedgerEntry {
  const StatementLedgerEntry({
    required this.serialNo,
    required this.date,
    required this.typeLabel,
    required this.isDue,
    required this.debitText,
    required this.creditText,
    required this.balanceText,
    required this.debitAmount,
    required this.creditAmount,
  });

  final int serialNo;
  final String date;
  final String typeLabel;
  final bool isDue;
  final String debitText;
  final String creditText;
  final String balanceText;
  final double debitAmount;
  final double creditAmount;
}

/// Summary search result item shown on [StatementScreen].
class SchemeStatementSummary {
  const SchemeStatementSummary({
    required this.depositId,
    required this.schemeTitle,
    required this.shareholderName,
    required this.dateText,
    required this.displayDate,
    required this.runningBalance,
    required this.entries,
    this.totalDebit,
    this.totalCredit,
  });

  final String depositId;
  final String schemeTitle;
  final String shareholderName;
  final String dateText;
  final String displayDate;
  final String runningBalance;
  final List<StatementLedgerEntry> entries;
  final double? totalDebit;
  final double? totalCredit;
}

/// Displays statement search filters and matching statement results for a scheme.
class StatementScreen extends StatefulWidget {
  const StatementScreen({
    super.key,
    required this.scheme,
    this.user,
    this.statementApi,
  });

  final MySchemeAccount scheme;
  final LoginUser? user;
  final StatementApi? statementApi;

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  late final TextEditingController _schemeController;
  late final TextEditingController _shareholderController;
  late final TextEditingController _depositIdController;
  late final TextEditingController _dateController;

  List<SchemeStatementSummary> _allStatements = <SchemeStatementSummary>[];
  List<SchemeStatementSummary> _matchingStatements =
      <SchemeStatementSummary>[];
  bool _isLoading = false;
  String? _errorMessage;

  bool get _shouldFetchRemote =>
      widget.statementApi != null ||
      (widget.scheme.id > 0 && widget.user != null);

  @override
  void initState() {
    super.initState();
    final SchemeStatementSummary defaults = _buildDefaultSummary();
    _schemeController = TextEditingController(text: defaults.schemeTitle);
    _shareholderController =
        TextEditingController(text: defaults.shareholderName);

    if (_shouldFetchRemote) {
      _depositIdController =
          TextEditingController(text: widget.scheme.accountNo.trim());
      _dateController = TextEditingController();
      _loadStatements();
    } else {
      _allStatements = <SchemeStatementSummary>[defaults];
      _matchingStatements = List<SchemeStatementSummary>.of(_allStatements);
      _depositIdController = TextEditingController(text: defaults.depositId);
      _dateController = TextEditingController(text: defaults.dateText);
    }
  }

  Future<void> _loadStatements() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final StatementApi api = widget.statementApi ?? StatementApi();
    try {
      final StatementApiResponse response = await api.fetchStatement(
        depositId: widget.scheme.id,
        user: widget.user,
      );
      if (!mounted) return;
      final List<SchemeStatementSummary> fetched = response.statements;
      if (fetched.isNotEmpty) {
        final SchemeStatementSummary first = fetched.first;
        if (first.schemeTitle.isNotEmpty) {
          _schemeController.text = first.schemeTitle;
        }
        if (first.shareholderName.isNotEmpty) {
          _shareholderController.text = first.shareholderName;
        }
        if (first.depositId.isNotEmpty) {
          _depositIdController.text = first.depositId;
        }
        if (first.dateText.isNotEmpty) {
          _dateController.text = first.dateText;
        }
      }
      setState(() {
        _allStatements = fetched;
        _matchingStatements = List<SchemeStatementSummary>.of(fetched);
        _isLoading = false;
      });
    } on StatementApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _allStatements = <SchemeStatementSummary>[];
        _matchingStatements = <SchemeStatementSummary>[];
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _allStatements = <SchemeStatementSummary>[];
        _matchingStatements = <SchemeStatementSummary>[];
        _errorMessage = 'Failed to load statement.';
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _schemeController.dispose();
    _shareholderController.dispose();
    _depositIdController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  double _parseAmount(String raw, double fallback) {
    final String cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '');
    final double? parsed = double.tryParse(cleaned);
    if (parsed == null || parsed <= 0) return fallback;
    return parsed;
  }

  String _formatDateInput(String formattedDate) {
    // Convert "05 Jan 2027" -> "05-01-2027" if possible, else default.
    const Map<String, String> months = <String, String>{
      'jan': '01',
      'feb': '02',
      'mar': '03',
      'apr': '04',
      'may': '05',
      'jun': '06',
      'jul': '07',
      'aug': '08',
      'sep': '09',
      'oct': '10',
      'nov': '11',
      'dec': '12',
    };
    final List<String> parts = formattedDate.trim().split(RegExp(r'\s+'));
    if (parts.length == 3) {
      final String day = parts[0].padLeft(2, '0');
      final String? month = months[parts[1].toLowerCase()];
      final String year = parts[2];
      if (month != null && year.length == 4) {
        return '$day-$month-$year';
      }
    }
    if (RegExp(r'^\d{2}-\d{2}-\d{4}$').hasMatch(formattedDate.trim())) {
      return formattedDate.trim();
    }
    return '08-12-2026';
  }

  String _two(int value) => value.toString().padLeft(2, '0');

  SchemeStatementSummary _buildDefaultSummary() {
    final MySchemeAccount scheme = widget.scheme;
    final String depositId =
        scheme.accountNo.trim().isNotEmpty ? scheme.accountNo.trim() : '2026/CERT/003';
    final String shortName = scheme.shortName.trim();
    final String fullName = scheme.fullName.trim();
    final String schemeTitle = fullName.toLowerCase().contains(shortName.toLowerCase())
        ? fullName
        : '$shortName $fullName'.trim();
    final String shareholderName =
        (widget.user?.name.trim().isNotEmpty == true)
            ? widget.user!.name.trim()
            : 'Member';
    final String displayDate = scheme.nextDueDate.trim().isNotEmpty
        ? scheme.nextDueDate.trim()
        : '08 Dec 2026';
    final String dateText = _formatDateInput(displayDate);

    final double installmentAmount = _parseAmount(scheme.contributionAmount, 1000);
    final String unitFormatted = CustomerSchemeItem.formatRupees(installmentAmount);

    final List<StatementLedgerEntry> entries = <StatementLedgerEntry>[
      StatementLedgerEntry(
        serialNo: 1,
        date: '03-12-2026',
        typeLabel: 'Due - 1',
        isDue: true,
        debitText: unitFormatted,
        creditText: '₹0',
        balanceText: unitFormatted,
        debitAmount: installmentAmount,
        creditAmount: 0,
      ),
      StatementLedgerEntry(
        serialNo: 2,
        date: '04-12-2026',
        typeLabel: 'Credit',
        isDue: false,
        debitText: '-',
        creditText: unitFormatted,
        balanceText: '₹0',
        debitAmount: 0,
        creditAmount: installmentAmount,
      ),
      StatementLedgerEntry(
        serialNo: 3,
        date: '05-12-2026',
        typeLabel: 'Due - 2',
        isDue: true,
        debitText: unitFormatted,
        creditText: '-',
        balanceText: unitFormatted,
        debitAmount: installmentAmount,
        creditAmount: 0,
      ),
      StatementLedgerEntry(
        serialNo: 4,
        date: '06-12-2026',
        typeLabel: 'Credit',
        isDue: false,
        debitText: '-',
        creditText: unitFormatted,
        balanceText: '₹0',
        debitAmount: 0,
        creditAmount: installmentAmount,
      ),
      StatementLedgerEntry(
        serialNo: 5,
        date: dateText,
        typeLabel: 'Due - 3',
        isDue: true,
        debitText: unitFormatted,
        creditText: '-',
        balanceText: unitFormatted,
        debitAmount: installmentAmount,
        creditAmount: 0,
      ),
    ];

    final String balanceText = scheme.schemeBalance.trim().isNotEmpty
        ? scheme.schemeBalance.trim()
        : unitFormatted;

    return SchemeStatementSummary(
      depositId: depositId,
      schemeTitle: schemeTitle.isNotEmpty ? schemeTitle : 'Scheme Statement',
      shareholderName: shareholderName,
      dateText: dateText,
      displayDate: displayDate,
      runningBalance: balanceText,
      entries: entries,
    );
  }

  void _applySearch() {
    final String dateQuery = _dateController.text.trim().toLowerCase();

    setState(() {
      if (dateQuery.isEmpty) {
        _matchingStatements = List<SchemeStatementSummary>.of(_allStatements);
        return;
      }

      final List<SchemeStatementSummary> filtered = <SchemeStatementSummary>[];
      for (final SchemeStatementSummary s in _allStatements) {
        final bool headerMatch =
            s.dateText.toLowerCase().contains(dateQuery) ||
                s.displayDate.toLowerCase().contains(dateQuery);
        final List<StatementLedgerEntry> matchingEntries = s.entries
            .where((StatementLedgerEntry e) =>
                e.date.toLowerCase().contains(dateQuery))
            .toList();
        if (headerMatch) {
          filtered.add(s);
        } else if (matchingEntries.isNotEmpty) {
          filtered.add(
            SchemeStatementSummary(
              depositId: s.depositId,
              schemeTitle: s.schemeTitle,
              shareholderName: s.shareholderName,
              dateText: s.dateText,
              displayDate: s.displayDate,
              runningBalance: s.runningBalance,
              entries: matchingEntries,
            ),
          );
        }
      }
      _matchingStatements = filtered;
    });
  }

  void _clearFilters() {
    _dateController.clear();
    setState(() {
      _matchingStatements = List<SchemeStatementSummary>.of(_allStatements);
    });
  }

  DateTime? _tryParseDmy(String raw) {
    final Match? m = RegExp(r'^(\d{2})-(\d{2})-(\d{4})$').firstMatch(raw.trim());
    if (m == null) return null;
    final int? d = int.tryParse(m.group(1)!);
    final int? mo = int.tryParse(m.group(2)!);
    final int? y = int.tryParse(m.group(3)!);
    if (d == null || mo == null || y == null) return null;
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    final DateTime candidate = DateTime(y, mo, d);
    if (candidate.year != y || candidate.month != mo || candidate.day != d) {
      return null;
    }
    return candidate;
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime minDate = DateTime(1990, 1, 1);
    DateTime initial = _tryParseDmy(_dateController.text) ?? today;
    if (initial.isBefore(minDate)) {
      initial = minDate;
    } else if (initial.isAfter(today)) {
      initial = today;
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateController.text =
          '${_two(picked.day)}-${_two(picked.month)}-${picked.year}';
    });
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
              'Statement',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8E5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _StatementInputField(
                        label: 'Scheme Name',
                        hintText: 'Scheme',
                        controller: _schemeController,
                        readOnly: true,
                      ),
                      const SizedBox(height: 12),
                      _StatementInputField(
                        label: 'Shareholder Name',
                        hintText: 'Shareholder',
                        controller: _shareholderController,
                        readOnly: true,
                      ),
                      const SizedBox(height: 12),
                      _StatementInputField(
                        label: 'Deposit ID',
                        hintText: 'Enter Deposit ID',
                        controller: _depositIdController,
                        readOnly: true,
                      ),
                      const SizedBox(height: 12),
                      _StatementInputField(
                        label: 'Date',
                        hintText: 'DD-MM-YYYY',
                        controller: _dateController,
                        keyboardType: TextInputType.datetime,
                        suffixIcon: IconButton(
                          onPressed: _pickDate,
                          icon: const Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                            color: kAppPrimaryColor,
                          ),
                          tooltip: 'Select date',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: ElevatedButton.icon(
                                onPressed: _applySearch,
                                icon: const Icon(Icons.search_rounded, size: 18),
                                label: const Text('Search'),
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
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: OutlinedButton(
                                onPressed: _clearFilters,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF111827),
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: Color(0xFFE2E8E5),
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
                                child: const Text('Clear'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Matching statement',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 10),
                if (_isLoading)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8E5)),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(color: kAppPrimaryColor),
                    ),
                  )
                else if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8E5)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: _loadStatements,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kAppPrimaryColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                else if (_matchingStatements.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8E5)),
                    ),
                    child: const Text(
                      'No matching statements found',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  )
                else
                  ..._matchingStatements.map(
                    (SchemeStatementSummary statement) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MatchingStatementCard(
                        statement: statement,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) =>
                                  StatementLedgerScreen(statement: statement),
                            ),
                          );
                        },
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

class _StatementInputField extends StatelessWidget {
  const _StatementInputField({
    required this.label,
    required this.hintText,
    required this.controller,
    this.readOnly = false,
    this.keyboardType,
    this.suffixIcon,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final bool readOnly;
  final TextInputType? keyboardType;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboardType,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF111827),
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF9CA3AF),
            ),
            filled: true,
            fillColor:
                readOnly ? const Color(0xFFF3F5F6) : const Color(0xFFFCFCFC),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            suffixIcon: suffixIcon,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8E5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: kAppPrimaryColor,
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MatchingStatementCard extends StatelessWidget {
  const _MatchingStatementCard({
    required this.statement,
    required this.onTap,
  });

  final SchemeStatementSummary statement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kSchemeSageSurfaceColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFDCE4DC)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${statement.depositId} · ${statement.displayDate}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kAppPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statement.schemeTitle,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Running balance: ${statement.runningBalance}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: kAppPrimaryColor,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Detailed rotated ledger table for a selected statement entry.
class StatementLedgerScreen extends StatelessWidget {
  const StatementLedgerScreen({
    super.key,
    required this.statement,
  });

  final SchemeStatementSummary statement;

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final List<StatementLedgerEntry> entries = statement.entries;
    final double totalDebit = statement.totalDebit ??
        entries.fold<double>(
          0,
          (double sum, StatementLedgerEntry e) => sum + e.debitAmount,
        );
    final double totalCredit = statement.totalCredit ??
        entries.fold<double>(
          0,
          (double sum, StatementLedgerEntry e) => sum + e.creditAmount,
        );
    final String totalDebitText = CustomerSchemeItem.formatRupees(totalDebit);
    final String totalCreditText = CustomerSchemeItem.formatRupees(totalCredit);
    final String finalBalance =
        entries.isNotEmpty ? entries.last.balanceText : statement.runningBalance;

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
              'Statement',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFDCE4DC)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: LayoutBuilder(
                        builder: (
                          BuildContext context,
                          BoxConstraints constraints,
                        ) {
                          return RotatedBox(
                            quarterTurns: 3,
                            child: SingleChildScrollView(
                              child: SizedBox(
                                width: constraints.maxHeight,
                                child: _buildLedgerTable(
                                  entries: entries,
                                  totalDebitText: totalDebitText,
                                  totalCreditText: totalCreditText,
                                  finalBalance: finalBalance,
                                  tableHeight: constraints.maxWidth,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final String ref =
                            '${statement.depositId} · ${statement.displayDate} · Balance $finalBalance';
                        try {
                          await Clipboard.setData(ClipboardData(text: ref));
                        } catch (_) {
                          // Ignore clipboard errors in headless/test environments.
                        }
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Statement reference copied'),
                            backgroundColor: kAppPrimaryColor,
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_all_rounded, size: 19),
                      label: const Text('Copy Statement Reference'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kAppPrimaryColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: kLoginFontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  Widget _buildLedgerTable({
    required List<StatementLedgerEntry> entries,
    required String totalDebitText,
    required String totalCreditText,
    required String finalBalance,
    required double tableHeight,
  }) {
    const double headerHeight = 46;
    const double footerHeight = 48;
    final int rowCount = entries.isEmpty ? 1 : entries.length;
    final double bodyRowHeight =
        ((tableHeight - headerHeight - footerHeight) / rowCount)
            .clamp(46.0, 90.0);

    return Table(
      border: const TableBorder(
        horizontalInside: BorderSide(color: Color(0xFFE5EAE8)),
        verticalInside: BorderSide(color: Color(0xFFE5EAE8)),
      ),
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(0.75),
        1: FlexColumnWidth(1.3),
        2: FlexColumnWidth(1.1),
        3: FlexColumnWidth(1.1),
        4: FlexColumnWidth(1.1),
        5: FlexColumnWidth(1.15),
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: kAppPrimaryColor),
          children: const [
            _LedgerHeaderCell('S.NO', height: headerHeight),
            _LedgerHeaderCell('DATE', height: headerHeight),
            _LedgerHeaderCell('TYPE', height: headerHeight),
            _LedgerHeaderCell('DEBIT', height: headerHeight),
            _LedgerHeaderCell('CREDIT', height: headerHeight),
            _LedgerHeaderCell('BALANCE', height: headerHeight),
          ],
        ),
        ...entries.map(
          (StatementLedgerEntry entry) => TableRow(
            decoration: const BoxDecoration(color: Colors.white),
            children: [
              _LedgerTextCell('${entry.serialNo}', height: bodyRowHeight),
              _LedgerTextCell(entry.date, height: bodyRowHeight),
              _LedgerTypeCell(
                label: entry.typeLabel,
                isDue: entry.isDue,
                height: bodyRowHeight,
              ),
              _LedgerTextCell(
                entry.debitText,
                height: bodyRowHeight,
                color: entry.isDue
                    ? const Color(0xFFB91C1C)
                    : const Color(0xFF6B7280),
                fontWeight: entry.isDue ? FontWeight.w700 : FontWeight.w500,
              ),
              _LedgerTextCell(
                entry.creditText,
                height: bodyRowHeight,
                color: const Color(0xFF111827),
                fontWeight:
                    entry.creditText == '-' ? FontWeight.w500 : FontWeight.w600,
              ),
              _LedgerTextCell(
                entry.balanceText,
                height: bodyRowHeight,
                fontWeight: FontWeight.w600,
              ),
            ],
          ),
        ),
        TableRow(
          decoration: const BoxDecoration(color: kSchemeSageSurfaceColor),
          children: [
            const _LedgerTextCell(
              '',
              height: footerHeight,
            ),
            const _LedgerTextCell(
              '',
              height: footerHeight,
            ),
            const _LedgerTextCell(
              'Total',
              height: footerHeight,
              fontWeight: FontWeight.w700,
            ),
            _LedgerTextCell(
              totalDebitText,
              height: footerHeight,
              color: const Color(0xFFB91C1C),
              fontWeight: FontWeight.w700,
            ),
            _LedgerTextCell(
              totalCreditText,
              height: footerHeight,
              fontWeight: FontWeight.w700,
            ),
            _LedgerTextCell(
              finalBalance,
              height: footerHeight,
              fontWeight: FontWeight.w700,
            ),
          ],
        ),
      ],
    );
  }
}

class _LedgerHeaderCell extends StatelessWidget {
  const _LedgerHeaderCell(this.text, {required this.height});

  final String text;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _LedgerTextCell extends StatelessWidget {
  const _LedgerTextCell(
    this.text, {
    required this.height,
    this.color,
    this.fontWeight = FontWeight.w500,
  });

  final String text;
  final double height;
  final Color? color;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: fontWeight,
              color: color ?? const Color(0xFF1F2937),
            ),
          ),
        ),
      ),
    );
  }
}

class _LedgerTypeCell extends StatelessWidget {
  const _LedgerTypeCell({
    required this.label,
    required this.isDue,
    required this.height,
  });

  final String label;
  final bool isDue;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: isDue ? const Color(0xFFB91C1C) : const Color(0xFFE3EFD8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: isDue ? Colors.white : kAppPrimaryColor,
            ),
          ),
        ),
      ),
    );
  }
}
