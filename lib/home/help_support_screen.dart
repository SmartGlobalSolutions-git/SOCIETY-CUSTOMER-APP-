import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/share_certificate_api.dart';
import 'package:society_customer_app/home/certificates_screen.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/login/login.dart';

class _FaqItemData {
  const _FaqItemData({
    required this.question,
    required this.answer,
    this.actionLabel,
  });

  final String question;
  final String answer;
  final String? actionLabel;
}

/// Help & Support screen featuring Member desk contact cards, expandable FAQs,
/// and a support request form.
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({
    super.key,
    this.user,
    this.certificateApi,
  });

  final LoginUser? user;
  final ShareCertificateApi? certificateApi;

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  static const String _helplinePhone = '1800 425 8910';
  static const String _supportEmail = 'support@rumsacsl.org';

  static const List<String> _topics = <String>[
    'Payment verification',
    'Scheme query',
    'Certificate assistance',
    'Account update',
  ];

  static const List<_FaqItemData> _faqs = <_FaqItemData>[
    _FaqItemData(
      question: 'How do I view my scheme or share certificates?',
      answer:
          'Open Certificates from the member menu to inspect your Scheme, '
          'Share, and Shareholder certificates anytime.',
      actionLabel: 'Open Certificates',
    ),
    _FaqItemData(
      question: 'When does a UPI or bank transfer update my ledger?',
      answer:
          'After uploading your payment screenshot in Submit Payment Proof, '
          'our desk verifies the transaction within 1–2 working days and updates '
          'your receipt and statement ledger automatically.',
    ),
    _FaqItemData(
      question: 'Where can I check installment dues and statements?',
      answer:
          'Go to My Schemes, select your enrolled scheme account, and tap '
          'Scheme Statement or review the Next installment section.',
    ),
  ];

  int _expandedFaqIndex = 0;
  String _selectedTopic = _topics.first;
  final TextEditingController _messageController = TextEditingController();
  String? _formError;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _copyContact(String label, String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
    } catch (_) {
      // Ignore clipboard errors in headless environments.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$label copied: $value',
          style: const TextStyle(fontFamily: kLoginFontFamily),
        ),
        backgroundColor: kAppPrimaryColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openCertificates() {
    if (DemoAccountHelper.isDemoUser(widget.user)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Certificates are available for registered society shareholders.',
            style: TextStyle(fontFamily: kLoginFontFamily),
          ),
          backgroundColor: kAppPrimaryColor,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => CertificatesScreen(
          user: widget.user,
          certificateApi: widget.certificateApi,
        ),
      ),
    );
  }

  void _submitSupportRequest() {
    final String message = _messageController.text.trim();
    if (message.isEmpty) {
      setState(() => _formError = 'Please enter your question or receipt number.');
      return;
    }

    FocusScope.of(context).unfocus();
    final String refCode =
        'TKT-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    _messageController.clear();
    setState(() => _formError = null);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Support request submitted ($_selectedTopic · $refCode)',
          style: const TextStyle(fontFamily: kLoginFontFamily),
        ),
        backgroundColor: kAppPrimaryColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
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
              'Help & Support',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            actions: [
              IconButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No new support updates',
                        style: TextStyle(fontFamily: kLoginFontFamily),
                      ),
                      backgroundColor: kAppPrimaryColor,
                      behavior: SnackBarBehavior.floating,
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.notifications_none_rounded, size: 22),
                tooltip: 'Notifications',
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroCard(),
                const SizedBox(height: 20),
                const Text(
                  'Direct contact',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _DirectContactCard(
                        icon: Icons.call_outlined,
                        title: 'Call helpline',
                        value: _helplinePhone,
                        onTap: () =>
                            _copyContact('Helpline number', _helplinePhone),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _DirectContactCard(
                        icon: Icons.mail_outline_rounded,
                        title: 'Email desk',
                        value: _supportEmail,
                        onTap: () =>
                            _copyContact('Support email', _supportEmail),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Common questions',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 10),
                ...List<Widget>.generate(_faqs.length, (int index) {
                  final _FaqItemData faq = _faqs[index];
                  final bool isExpanded = _expandedFaqIndex == index;
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: index == _faqs.length - 1 ? 0 : 10,
                    ),
                    child: _FaqAccordionCard(
                      faq: faq,
                      isExpanded: isExpanded,
                      onToggle: () {
                        setState(() {
                          _expandedFaqIndex = isExpanded ? -1 : index;
                        });
                      },
                      onActionTap: faq.actionLabel != null
                          ? _openCertificates
                          : null,
                    ),
                  );
                }),
                const SizedBox(height: 20),
                _buildSupportRequestCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF18564F), kAppPrimaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Member desk',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: kSchemeBadgeLimeColor,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'How can we help?',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Reach our society support desk for scheme queries, payment '
            'verification, or certificate assistance.',
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.9),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9999),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.access_time_rounded,
                  size: 14,
                  color: kSchemeBadgeLimeColor,
                ),
                SizedBox(width: 6),
                Text(
                  'Mon – Sat · 9:30 AM – 5:30 PM',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupportRequestCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8E5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Raise a support request',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Send a note to your branch officer and receive a ticket reference.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: Color(0xFF4B5563),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Topic',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFCFCFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFD5DDD8)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedTopic,
                isExpanded: true,
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(12),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF4B5563),
                ),
                style: const TextStyle(
                  fontFamily: kLoginFontFamily,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF111827),
                ),
                items: _topics
                    .map(
                      (String topic) => DropdownMenuItem<String>(
                        value: topic,
                        child: Text(topic),
                      ),
                    )
                    .toList(),
                onChanged: (String? value) {
                  if (value != null) {
                    setState(() => _selectedTopic = value);
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Message',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _messageController,
            maxLines: 3,
            onChanged: (_) {
              if (_formError != null) {
                setState(() => _formError = null);
              }
            },
            style: const TextStyle(
              fontFamily: kLoginFontFamily,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF111827),
            ),
            decoration: InputDecoration(
              hintText: 'Describe your question or include a receipt number...',
              hintStyle: const TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 13,
                color: Color(0xFF9CA3AF),
              ),
              filled: true,
              fillColor: const Color(0xFFFCFCFC),
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFD5DDD8)),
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
          if (_formError != null) ...[
            const SizedBox(height: 8),
            Text(
              _formError!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFFB91C1C),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              onPressed: _submitSupportRequest,
              icon: const Icon(Icons.send_rounded, size: 17),
              label: const Text('Send support request'),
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
        ],
      ),
    );
  }
}

class _DirectContactCard extends StatelessWidget {
  const _DirectContactCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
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
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8E5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: kSchemeSageSurfaceColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: kAppPrimaryColor),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF6B7280),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FaqAccordionCard extends StatelessWidget {
  const _FaqAccordionCard({
    required this.faq,
    required this.isExpanded,
    required this.onToggle,
    this.onActionTap,
  });

  final _FaqItemData faq;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8E5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      faq.question,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFF4B5563),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1, color: Color(0xFFE5EAE8)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    faq.answer,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      color: Color(0xFF4B5563),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (faq.actionLabel != null && onActionTap != null) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: onActionTap,
                      child: Text(
                        faq.actionLabel!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: kAppPrimaryColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
