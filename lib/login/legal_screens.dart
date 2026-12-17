import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/login/login.dart';

class _LegalSectionData {
  const _LegalSectionData({required this.title, required this.body});

  final String title;
  final String body;
}

/// Full-page Terms and Conditions screen opened from [LoginScreen].
class TermsAndConditionsScreen extends StatelessWidget {
  const TermsAndConditionsScreen({super.key});

  static const List<_LegalSectionData> _sections = <_LegalSectionData>[
    _LegalSectionData(
      title: '1. Account Access & Eligibility',
      body:
          'Access to the Rural and Urban Multistate Agriculture Co-operative '
          'Society Ltd mobile application is restricted to registered society '
          'members using their verified mobile number and one-time password '
          '(OTP) authentication.',
    ),
    _LegalSectionData(
      title: '2. Deposit & Scheme Accounts',
      body:
          'All scheme balances, installment counts, maturity projections, and '
          'receipts displayed in the app reflect society records for your '
          'enrolled deposit accounts and are governed by society bylaws.',
    ),
    _LegalSectionData(
      title: '3. Installment Payments & Proof Submission',
      body:
          'When paying installments via UPI or bank transfer, you agree to '
          'upload genuine payment screenshots. Submitted proofs are subject to '
          'society verification before official receipt confirmation.',
    ),
    _LegalSectionData(
      title: '4. Responsible Use',
      body:
          'You are responsible for keeping your mobile device and OTP codes '
          'confidential and must not share account access or submit '
          'fraudulent payment records.',
    ),
    _LegalSectionData(
      title: '5. Updates & Governing Rules',
      body:
          'The society may update these terms as services evolve. Continued use '
          'of the application constitutes acceptance of the latest terms.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScaffold(
      appBarTitle: 'Terms and Conditions',
      headerBadge: 'Member Agreement',
      headerSubtitle: 'Please review the terms governing your use of the society mobile application.',
      headerIcon: Icons.gavel_rounded,
      sections: _sections,
    );
  }
}

/// Full-page Privacy Policy screen opened from [LoginScreen].
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const List<_LegalSectionData> _sections = <_LegalSectionData>[
    _LegalSectionData(
      title: '1. Information We Collect',
      body:
          'To provide cooperative society shareholder services, we collect:\n'
          '• Membership & Profile Information: Full name, registered mobile '
          'number (for OTP login), email address, member ID, and society '
          'deposit/scheme account records.\n'
          '• KYC & Account Records: KYC details (such as PAN and Aadhaar '
          'numbers) and scheme/receipt records displayed from society records.\n'
          '• Payment Proof Uploads: Payment screenshots selected by you via '
          'the photo picker for installment verification.\n'
          '• Device & Location Information: Device ID and approximate/fine '
          'location coordinates used only during active login, version checks, '
          'and API security verification (with fallback coordinates if location '
          'is turned off).\n'
          '• Permissions Requested: Internet (HTTPS API communication), '
          'Location (while-in-use security checks), and Photos/Storage '
          '(selecting payment screenshots and saving society UPI QR codes).',
    ),
    _LegalSectionData(
      title: '2. How We Use Your Information',
      body:
          'We use your information strictly to:\n'
          '• Authenticate your shareholder account via mobile OTP\n'
          '• Display enrolled deposit schemes, statements, certificates, and '
          'receipt history\n'
          '• Verify uploaded installment payment proofs\n'
          '• Maintain app security, version integrity, and fraud prevention\n'
          '• Respond to member complaints and customer support inquiries\n\n'
          'We do NOT use your data for advertising, marketing, third-party '
          'analytics, or cross-app tracking.',
    ),
    _LegalSectionData(
      title: '3. What We Do NOT Do',
      body:
          'We do NOT sell or rent your personal data, share data with '
          'advertisers, track users across other apps or websites, collect '
          'background location, or access SMS messages or contact lists.',
    ),
    _LegalSectionData(
      title: '4. Data Sharing',
      body:
          'We do not share your personal data with third parties, except as '
          'required by law or regulatory authorities governing co-operative '
          'societies. Data is never shared for advertising or marketing.',
    ),
    _LegalSectionData(
      title: '5. Data Storage, Security & Retention',
      body:
          'All communication between the app and Rural Society servers uses '
          'encrypted HTTPS. Session credentials are stored locally in private '
          'app storage (`allowBackup=false`) and cleared when you log out or '
          'uninstall the app. Society financial and statutory membership '
          'records are retained as required by applicable co-operative laws.',
    ),
    _LegalSectionData(
      title: '6. Your Rights & Account / Data Deletion',
      body:
          'You may request access, correction, or deletion of your app account '
          'and personal data, or withdraw device permissions at any time from '
          'device Settings. To request account or data deletion, email us at '
          'sgsapp20@gmail.com with your registered mobile number and member ID.',
    ),
    _LegalSectionData(
      title: '7. Children’s Privacy',
      body:
          'Society Shareholder is intended only for registered adult members '
          '(18 years and older). We do not knowingly collect personal data from '
          'children under 18.',
    ),
    _LegalSectionData(
      title: '8. Changes to This Policy',
      body:
          'We may update this Privacy Policy occasionally. Updates will appear '
          'on this page and in-app with a revised effective date.',
    ),
    _LegalSectionData(
      title: '9. Contact Us',
      body:
          'Rural and Urban Multistate Agriculture Co-operative Society Ltd\n'
          'App Name: Society Shareholder\n'
          'Email: sgsapp20@gmail.com\n'
          'Phone: +91 9047099444',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScaffold(
      appBarTitle: 'Privacy Policy',
      headerBadge: 'Data Protection',
      headerSubtitle:
          'Rural and Urban Multistate Agriculture Co-operative Society Ltd — Society Shareholder App Privacy Policy (Effective: 14 Dec 2026).',
      headerIcon: Icons.privacy_tip_outlined,
      sections: _sections,
    );
  }
}

class _LegalDocumentScaffold extends StatelessWidget {
  const _LegalDocumentScaffold({
    required this.appBarTitle,
    required this.headerBadge,
    required this.headerSubtitle,
    required this.headerIcon,
    required this.sections,
  });

  final String appBarTitle;
  final String headerBadge;
  final String headerSubtitle;
  final IconData headerIcon;
  final List<_LegalSectionData> sections;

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
          backgroundColor: const Color(0xFFF5F7F6),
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
            title: Text(
              appBarTitle,
              style: const TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: kAppPrimaryColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(headerIcon, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              headerBadge,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              appBarTitle,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              headerSubtitle,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ...sections.map(
                  (_LegalSectionData section) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8E5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            section.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: kAppPrimaryColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            section.body,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.48,
                              color: Color(0xFF374151),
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
      ),
    );
  }
}
