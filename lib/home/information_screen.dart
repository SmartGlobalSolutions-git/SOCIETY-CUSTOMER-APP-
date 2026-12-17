import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/login/login.dart';

const Color kInfoGoldBorderColor = Color(0xFFBDB37B);

/// Displays society overview, offered hours, contact details, and guidelines.
class InformationScreen extends StatefulWidget {
  const InformationScreen({super.key});

  @override
  State<InformationScreen> createState() => _InformationScreenState();
}

class _InformationScreenState extends State<InformationScreen> {
  bool _servicesExpanded = false;

  static const List<String> _offeredServices = [
    'Fixed Deposit (FD) Schemes',
    'Recurring Deposit (RD) Schemes',
    'Member Savings & Share Capital',
    'Agricultural & Member Loans',
    'Instant Receipt & Account Passbook',
  ];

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
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              tooltip: 'Back',
            ),
            title: const Text(
              'Information',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 20,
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
                _buildAboutSection(),
                const SizedBox(height: 14),
                _buildServiceOfferedSection(),
                const SizedBox(height: 14),
                _buildOfferedHoursSection(),
                const SizedBox(height: 14),
                _buildContactUsSection(),
                const SizedBox(height: 14),
                _buildImportantGuidelinesSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAboutSection() {
    return _SectionBox(
      icon: Icons.info_outline_rounded,
      title: 'About Our Society',
      borderColor: kAppPrimaryColor,
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Text(
          'Society App helps residents receive updates, alerts, and '
          'announcements from society admins, making community '
          'communication simple and organized.',
          style: TextStyle(
            fontSize: 13.5,
            color: Color(0xFF1F2937),
            height: 1.45,
          ),
        ),
      ),
    );
  }

  Widget _buildServiceOfferedSection() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kAppPrimaryColor, width: 1.1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () {
                setState(() => _servicesExpanded = !_servicesExpanded);
              },
              child: Container(
                height: 42,
                color: kAppPrimaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.settings_suggest_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Service Offered',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Icon(
                      _servicesExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
            if (_servicesExpanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _offeredServices.map((String service) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: kAppPrimaryColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              service,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: Color(0xFF1F2937),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfferedHoursSection() {
    return _SectionBox(
      icon: Icons.access_time_rounded,
      title: 'Offered Hours',
      borderColor: kInfoGoldBorderColor,
      child: const Column(
        children: [
          _HoursRow(
            day: 'Monday - Friday',
            hours: '9:00am - 5:00pm',
            hoursColor: kAppPrimaryColor,
          ),
          Divider(height: 1, color: Color(0xFFE5E7EB)),
          _HoursRow(
            day: 'Saturday',
            hours: '9:00am - 2:00pm',
            hoursColor: kAppPrimaryColor,
          ),
          Divider(height: 1, color: Color(0xFFE5E7EB)),
          _HoursRow(
            day: 'Sunday',
            hours: 'closed',
            hoursColor: Color(0xFFD93025),
          ),
        ],
      ),
    );
  }

  Widget _buildContactUsSection() {
    return _SectionBox(
      icon: Icons.person_rounded,
      title: 'Contact us',
      borderColor: kInfoGoldBorderColor,
      bodyColor: const Color(0xFFFCFBF7),
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          children: [
            _ContactItemCard(
              icon: Icons.location_on_outlined,
              label: 'Address',
              value: '123, MG Road, Bangalore',
            ),
            SizedBox(height: 12),
            _ContactItemCard(
              icon: Icons.mail_outline_rounded,
              label: 'Email',
              value: 'info@cooperativesociety.com',
            ),
            SizedBox(height: 12),
            _ContactItemCard(
              icon: Icons.call_outlined,
              label: 'Phone',
              value: '+91 80 1234 5678',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportantGuidelinesSection() {
    return const _SectionBox(
      title: 'Important Guidelines',
      borderColor: kInfoGoldBorderColor,
      bodyColor: Color(0xFFFCFBF7),
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          children: [
            _GuidelineCard(
              title: 'Membership',
              description:
                  'Members must maintain a minimum share capital of ₹1,000.',
              backgroundColor: Color(0xFFFAF4D3),
              borderColor: Color(0xFFE3C869),
              titleColor: Color(0xFFB58900),
            ),
            SizedBox(height: 12),
            _GuidelineCard(
              title: 'Loan Eligibility',
              description:
                  'Members must be active for at least 6 months to apply for loans.',
              backgroundColor: Color(0xFFE1F1FF),
              borderColor: Color(0xFF7BC0F8),
              titleColor: Color(0xFF1A8FE3),
            ),
            SizedBox(height: 12),
            _GuidelineCard(
              title: 'Deposit Insurance',
              description:
                  'All deposits are insured up to ₹5,00,000 as per regulations.',
              backgroundColor: Color(0xFFD9F7DC),
              borderColor: Color(0xFF73D882),
              titleColor: Color(0xFF1FA332),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionBox extends StatelessWidget {
  const _SectionBox({
    required this.title,
    required this.borderColor,
    required this.child,
    this.icon,
    this.bodyColor = Colors.white,
  });

  final IconData? icon;
  final String title;
  final Color borderColor;
  final Color bodyColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: bodyColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 40,
              color: kAppPrimaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: 19),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _HoursRow extends StatelessWidget {
  const _HoursRow({
    required this.day,
    required this.hours,
    required this.hoursColor,
  });

  final String day;
  final String hours;
  final Color hoursColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            day,
            style: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            hours,
            style: TextStyle(
              fontSize: 13.5,
              color: hoursColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactItemCard extends StatelessWidget {
  const _ContactItemCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD8CE9B), width: 1.0),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: kAppPrimaryColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuidelineCard extends StatelessWidget {
  const _GuidelineCard({
    required this.title,
    required this.description,
    required this.backgroundColor,
    required this.borderColor,
    required this.titleColor,
  });

  final String title;
  final String description;
  final Color backgroundColor;
  final Color borderColor;
  final Color titleColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF6B7280),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
