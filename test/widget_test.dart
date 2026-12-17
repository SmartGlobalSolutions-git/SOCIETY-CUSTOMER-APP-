import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:society_customer_app/api_service/home_schemes_api.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/api_service/payment_proof_api.dart';
import 'package:society_customer_app/api_service/payment_qr_api.dart';
import 'package:society_customer_app/api_service/profile_api.dart';
import 'package:society_customer_app/api_service/receipts_api.dart';
import 'package:society_customer_app/api_service/scheme_api.dart';
import 'package:society_customer_app/api_service/scheme_details_api.dart';
import 'package:society_customer_app/api_service/session_storage.dart';
import 'package:society_customer_app/api_service/share_certificate_api.dart';
import 'package:society_customer_app/api_service/statement_api.dart';
import 'package:society_customer_app/api_service/version_api.dart';
import 'package:society_customer_app/home/app_bottom_nav_bar.dart';
import 'package:society_customer_app/home/certificates_screen.dart';
import 'package:society_customer_app/home/help_support_screen.dart';
import 'package:society_customer_app/home/home.dart';
import 'package:society_customer_app/home/make_payment_screen.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/profile_screen.dart';
import 'package:society_customer_app/home/receipt_screen.dart';
import 'package:society_customer_app/home/scheme_account_details_screen.dart';
import 'package:society_customer_app/home/society_schemes_screen.dart';
import 'package:society_customer_app/home/statement_screen.dart';
import 'package:society_customer_app/login/legal_screens.dart';
import 'package:society_customer_app/login/login.dart';
import 'package:society_customer_app/login/splash.dart';

void main() {
  VersionApi createUpToDateVersionApi() => VersionApi(
        versionLoader: () async => '1.0.0',
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient(
          (http.Request request) async => http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'status': 'up_to_date',
              'update_required': false,
            }),
            200,
          ),
        ),
      );

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.societyshareholder.app/session'),
      (MethodCall call) async {
        return null;
      },
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.societyshareholder.app/app_info'),
      (MethodCall call) async {
        if (call.method == 'getAppVersion') return '1.0.0';
        return true;
      },
    );
  });

  testWidgets(
    'Splash screen requests location permission and transitions to LoginScreen',
    (WidgetTester tester) async {
      bool permissionRequested = false;
      await tester.pumpWidget(
        MaterialApp(
          home: SplashScreen(
            sessionStorage: SessionStorage(loadOverride: () async => null),
            versionApi: createUpToDateVersionApi(),
            onRequestPermissions: () async {
              permissionRequested = true;
            },
          ),
        ),
      );

      expect(permissionRequested, isTrue);
      // Starts on SplashScreen before transitioning.
      expect(find.text('Log In'), findsNothing);

      // Advance through logo reveal + typing animation + hold + fade transition.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(find.text('Log In'), findsOneWidget);
    },
  );

  testWidgets(
    'Indian mobile number validation and OTP bottom sheet flow',
    (WidgetTester tester) async {
      final MockClient mockClient = MockClient((http.Request request) async {
        expect(
          request.url.toString(),
          'https://ruralsociety.coop.in/wapp/api/mobile/',
        );
        expect(request.method, 'POST');
        final Map<String, String> fields = request.bodyFields;

        if (fields['type'] == '2530') {
          expect(fields['cid'], '83284898');
          expect(fields['mobile'], '6383332149');
          expect(fields['device_id'], 'test_device_123');
          expect(fields['lt'], '11.0168');
          expect(fields['ln'], '76.9558');

          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Allow to next page',
              'user_id': 3,
              'cid': 83284898,
              'comp_name': 'RUMSA co-operative society ltd',
              'name': 'Test Dhiwa',
              'mobile': '6383332149',
              'otp': '171439',
              'device_id': 'test_device_123',
              'f_token': '4231315d7d188833e5820ea182e10fa7',
            }),
            200,
          );
        }

        expect(fields['type'], '2531');
        expect(fields['cid'], '83284898');
        expect(fields['mobile'], '6383332149');
        expect(fields['otp'], '171439');
        expect(fields['f_token'], '4231315d7d188833e5820ea182e10fa7');
        expect(fields['device_id'], 'test_device_123');
        expect(fields['lt'], '11.0168');
        expect(fields['ln'], '76.9558');

        return http.Response(
          jsonEncode(<String, dynamic>{
            'error': false,
            'error_msg': 'Login Successful',
            'user': {
              'uid': 3,
              'cid': 83284898,
              'led_id': 3,
              'mem_id': 'TN/CBE/MTP/1001',
              'name': 'Test Dhiwa',
              'mobile': '6383332149',
              'email': 'rajraj638335@gmail.com',
              'bid': '',
              'route': '',
              'def_acc': '',
              'comp_name': 'RUMSA co-operative society ltd',
              'token': '4231315d7d188833e5820ea182e10fa7',
              'device_id': 'test_device_123',
            },
          }),
          200,
        );
      });

      final LoginApi loginApi = LoginApi(
        client: mockClient,
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
      );

      final MySchemesApi mockMySchemesApi = MySchemesApi(
        clock: () => DateTime(2026, 12, 8),
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          expect(request.bodyFields['type'], '2532');
          expect(request.bodyFields['id'], '3');
          expect(
            request.bodyFields['f_token'],
            '4231315d7d188833e5820ea182e10fa7',
          );
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Success',
              'led_id': 3,
              'name': 'Test Dhiwa',
              'count': 2,
              'schemes': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 4,
                  'cert_no': '2026/CERT/004',
                  'fdrd_no': '',
                  'scheme_code': 'TN/CBE/MTP/DVMSB/1001',
                  'scheme_type': 2,
                  'date': '2026-12-03',
                  'branch': '2',
                  'mem_id': 'TN/CBE/MTP/1001',
                  'fh_name': 'Sathish',
                  'contact_no': '6383332149',
                  'installment': '100000.00',
                  'period': 12,
                  'roi': '0.00',
                  'amount': '100000.00',
                  'amount_words': 'One Lakh Only',
                  'mat_date': '2027-12-03',
                },
                <String, dynamic>{
                  'id': 1,
                  'cert_no': '2026/CERT/001',
                  'fdrd_no': '',
                  'scheme_code': 'TN/CBE/MTP/SDSB/1001',
                  'scheme_type': 1,
                  'date': '2026-06-11',
                  'branch': '2',
                  'mem_id': 'TN/CBE/MTP/1001',
                  'fh_name': 'Sathish',
                  'contact_no': '6383332149',
                  'installment': '100.00',
                  'period': 12,
                  'roi': '0.00',
                  'amount': '36000.00',
                  'amount_words': 'Thirty Six Thousand Only',
                  'mat_date': '2027-06-11',
                },
              ],
            }),
            200,
          );
        }),
      );

      final SchemeDetailsApi mockSchemeDetailsApi = SchemeDetailsApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          expect(request.bodyFields['type'], '2533');
          expect(request.bodyFields['id'], '4');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'id': 4,
              'cert_no': '2026/CERT/004',
              'scheme_code': 'TN/CBE/MTP/DVMSB/1001',
              'paid_count': 1,
              'pending_count': 11,
              'error_msg': 'Next due',
              'next_due': <String, dynamic>{
                'date': '2027-01-03',
                'amount': 100000,
                'paid': 0,
                'balance': '100000',
                'is_overdue': false,
              },
              'balance_amount': 100000,
              'overdue_count': 0,
            }),
            200,
          );
        }),
      );

      final HomeSchemesApi mockHomeSchemesApi = HomeSchemesApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          expect(request.bodyFields['type'], '2543');
          expect(request.bodyFields['id'], '3');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Success',
              'name': 'Test Dhiwa',
              'mem_id': 'TN/CBE/MTP/1001',
              'count': 2,
              'schemes': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 5,
                  'scheme_name': 'Akshaya Multiple Sharing Benifit Scheme',
                  'balance': 46000,
                },
                <String, dynamic>{
                  'id': 4,
                  'scheme_name':
                      'Dhana Viruksham Monthly Sharing Benifit Scheme',
                  'balance': 100000,
                },
              ],
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            loginApi: loginApi,
            homeSchemesApi: mockHomeSchemesApi,
            mySchemesApi: mockMySchemesApi,
            schemeDetailsApi: mockSchemeDetailsApi,
          ),
        ),
      );

      expect(find.text('Log In'), findsOneWidget);
      expect(find.text('Enter the mobile number'), findsOneWidget);
      expect(find.text('Get OTP'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);

      // Tapping Get OTP with empty input shows required error.
      await tester.tap(find.text('Get OTP'));
      await tester.pump();
      expect(find.text('Please enter your mobile number'), findsOneWidget);
      expect(find.text('Verify OTP'), findsNothing);

      // Non-Indian number (starting with 1-5) is rejected.
      await tester.enterText(find.byType(TextField), '1234567890');
      await tester.tap(find.text('Get OTP'));
      await tester.pump();
      expect(
        find.text('Please enter a valid 10-digit Indian mobile number'),
        findsOneWidget,
      );
      expect(find.text('Verify OTP'), findsNothing);

      // Valid Indian mobile number opens OTP sheet only when Get OTP is tapped.
      await tester.enterText(find.byType(TextField), '6383332149');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Verify OTP'), findsNothing);

      await tester.tap(find.text('Get OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Verify OTP'), findsOneWidget);
      expect(find.text('VERIFY & CONTINUE'), findsOneWidget);
      expect(find.text('Wrong Number ?'), findsOneWidget);

      // Enter 6-digit OTP across the 6 OTP boxes and verify.
      final Finder otpFields = find.byType(TextField);
      expect(otpFields, findsNWidgets(7)); // 1 phone field + 6 OTP digit boxes
      const String otpCode = '171439';
      for (int i = 0; i < 6; i++) {
        await tester.enterText(otpFields.at(i + 1), otpCode[i]);
      }
      await tester.tap(find.text('VERIFY & CONTINUE'));
      await tester.pumpAndSettle();

      expect(find.text('Verify OTP'), findsNothing);
      expect(find.text('RUMSA CO-OPERATIVE SOCIETY LTD'), findsOneWidget);
      expect(find.text('Test Dhiwa'), findsOneWidget);
      expect(
        find.text('Shareholder ID - TN/CBE/MTP/1001', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Select Schemes'), findsOneWidget);
      expect(
        find.text('Akshaya Multiple Sharing Benifit Scheme'),
        findsOneWidget,
      );
      expect(find.text('Scheme Balance'), findsOneWidget);
      expect(find.text('46,000'), findsOneWidget);
      expect(find.text('View Scheme Details'), findsOneWidget);
      expect(find.text('Services'), findsOneWidget);
      expect(find.text('My\nSchemes'), findsOneWidget);
      expect(find.text('Receipt'), findsOneWidget);
      expect(find.text('Society\nSchemes'), findsOneWidget);
      expect(find.text('Information'), findsOneWidget);
      expect(find.text('Complaint'), findsOneWidget);
      expect(find.text('Certificate'), findsOneWidget);
      expect(find.text('Request'), findsNothing);
      expect(find.text('News'), findsNothing);
      expect(find.text('Forms'), findsNothing);
      expect(find.byType(AppBottomNavBar), findsOneWidget);

      // Verify HomeScreen scheme dropdown switching and View Scheme Details link.
      await tester.tap(find.text('Akshaya Multiple Sharing Benifit Scheme'));
      await tester.pumpAndSettle();
      await tester
          .tap(find.text('Dhana Viruksham Monthly Sharing Benifit Scheme').last);
      await tester.pumpAndSettle();
      expect(find.text('1,00,000'), findsOneWidget);

      await tester.tap(find.text('View Scheme Details'));
      await tester.pumpAndSettle();
      expect(find.text('Scheme Account Details'), findsOneWidget);
      expect(find.text('2026/CERT/004'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Tapping My Schemes opens MySchemesScreen, then tapping Akshaya opens SchemeAccountDetailsScreen.
      await tester.ensureVisible(find.text('My\nSchemes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My\nSchemes'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('My Schemes'),
        ),
        findsOneWidget,
      );
      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Dhana Viruksham'), findsOneWidget);

      await tester.tap(find.text('Dhana Viruksham'));
      await tester.pumpAndSettle();

      expect(find.text('Scheme Account Details'), findsOneWidget);
      expect(find.text('2026/CERT/004'), findsOneWidget);
      expect(find.text('Scheme Duration'), findsOneWidget);
      expect(find.text('Scheme\nStatement'), findsOneWidget);
      expect(find.text('Passbook'), findsOneWidget);
      expect(find.text('Pay installment'), findsOneWidget);
    },
  );

  testWidgets(
    'SocietySchemesScreen fetches schemes and filters FD and RD tabs',
    (WidgetTester tester) async {
      final MockClient mockClient = MockClient((http.Request request) async {
        expect(
          request.url.toString(),
          'https://ruralsociety.coop.in/wapp/api/mobile/',
        );
        expect(request.method, 'POST');
        expect(request.bodyFields, <String, String>{
          'type': '2509',
          'cid': '83284898',
          'device_id': '13',
          'lt': '11',
          'ln': '11',
        });

        return http.Response(
          jsonEncode(<String, dynamic>{
            'error': false,
            'message': 'Data fetched successfully',
            'count': 6,
            'data': [
              {
                'id': 1,
                'name': 'Surabhi Daily Sharing Benifit Scheme',
                'code': 'SDSB',
                'scheme_type': 1,
                'scheme_type_name': 'FD',
                'scheme_img': '',
              },
              {
                'id': 2,
                'name': 'Akshaya Multiple Sharing Benifit Scheme',
                'code': 'AMSB',
                'scheme_type': 1,
                'scheme_type_name': 'FD',
                'scheme_img': '',
              },
              {
                'id': 3,
                'name': 'Dhana Viruksham Monthly Sharing Benifit Scheme',
                'code': 'DVMSB',
                'scheme_type': 2,
                'scheme_type_name': 'RD',
                'scheme_img': '',
              },
              {
                'id': 4,
                'name': 'Viruksham Fixed sharing Benifit scheme',
                'code': 'VFSB',
                'scheme_type': 2,
                'scheme_type_name': 'RD',
                'scheme_img': '',
              },
            ],
          }),
          200,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: SocietySchemesScreen(
            schemeApi: SchemeApi(client: mockClient),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Schemes'), findsOneWidget);
      expect(
        find.text('Surabhi Daily Sharing Benifit Scheme'),
        findsOneWidget,
      );
      expect(
        find.text('Akshaya Multiple Sharing Benifit Scheme'),
        findsOneWidget,
      );
      expect(
        find.text('Dhana Viruksham Monthly Sharing Benifit Scheme'),
        findsNothing,
      );

      await tester.tap(find.text('RD (Recurring Deposit)'));
      await tester.pumpAndSettle();

      expect(
        find.text('Dhana Viruksham Monthly Sharing Benifit Scheme'),
        findsOneWidget,
      );
      expect(
        find.text('Viruksham Fixed sharing Benifit scheme'),
        findsOneWidget,
      );
      expect(
        find.text('Surabhi Daily Sharing Benifit Scheme'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Tapping Information on HomeScreen opens InformationScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: HomeScreen()),
      );

      await tester.ensureVisible(find.text('Information'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Information'));
      await tester.pumpAndSettle();

      expect(find.text('Information'), findsOneWidget);
      expect(find.text('About Our Society'), findsOneWidget);
      expect(find.text('Service Offered'), findsOneWidget);
      expect(find.text('Offered Hours'), findsOneWidget);
      expect(find.text('Contact us'), findsOneWidget);
      expect(find.text('Important Guidelines'), findsOneWidget);

      await tester.tap(find.text('Service Offered'));
      await tester.pumpAndSettle();
      expect(find.text('Fixed Deposit (FD) Schemes'), findsOneWidget);
    },
  );

  testWidgets(
    'Tapping Receipt on HomeScreen opens ReceiptScreen and Paid item opens PaymentReceiptScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: HomeScreen()),
      );

      await tester.ensureVisible(find.text('Receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Receipt'));
      await tester.pumpAndSettle();

      expect(find.text('Receipt'), findsOneWidget);
      expect(find.text('Receipt history'), findsOneWidget);
      expect(find.text('Akshaya'), findsOneWidget);
      expect(find.text('Ayush'), findsOneWidget);

      // Filter to Paid only.
      await tester.tap(find.text('Paid'));
      await tester.pumpAndSettle();
      expect(find.text('Akshaya'), findsOneWidget);
      expect(find.text('Ayush'), findsNothing);

      // Tapping paid item opens PaymentReceiptScreen.
      await tester.tap(find.text('Akshaya'));
      await tester.pumpAndSettle();

      expect(find.text('Payment receipt'), findsOneWidget);
      expect(find.text('Payment received'), findsOneWidget);
      expect(find.text('DEMO-0126'), findsOneWidget);
      expect(find.text('Copy receipt reference'), findsOneWidget);
    },
  );

  testWidgets(
    'Tapping Complaint opens ComplaintsScreen and Menu icon opens side drawer',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: HomeScreen()),
      );

      // Open side menu drawer via hamburger icon.
      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Society Member'), findsOneWidget);
      expect(find.text('Shareholder ID · M-0142'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Home'),
        ),
        findsNothing,
      );
      expect(find.text('Explore Schemes'), findsOneWidget);
      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Terms and Conditions'), findsOneWidget);
      expect(find.text('Help & Support'), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('My Schemes'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Receipt History'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Payment Receipts'),
        ),
        findsNothing,
      );

      // Open ProfileScreen from My Profile menu item, then navigate back.
      await tester.tap(find.text('My Profile'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Profile'),
        ),
        findsOneWidget,
      );
      expect(find.text('Contact details'), findsOneWidget);
      expect(find.text('KYC details'), findsOneWidget);
      expect(find.text('PAN Number'), findsOneWidget);
      expect(find.text('Aadhaar'), findsOneWidget);
      expect(find.text('Account shortcuts'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
      expect(find.text('Share Capital & Dividends'), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Complaints screen via Complaint service card.
      await tester.ensureVisible(find.text('Complaint'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Complaint'));
      await tester.pumpAndSettle();

      expect(find.text('Complaints'), findsOneWidget);
      expect(find.text('Your Feedback Matters'), findsOneWidget);
      expect(find.text('Register New Complaint'), findsOneWidget);
      expect(find.text('Delay in loan processing'), findsOneWidget);
      expect(find.text('Need Immediate Assistance?'), findsOneWidget);
    },
  );

  testWidgets(
    'Pay installment opens MakePaymentScreen, loads type 2535 QR, saves QR to gallery, and submits proof',
    (WidgetTester tester) async {
      int pickCount = 0;
      Map<String, String>? capturedQrParams;
      Uint8List? savedQrBytes;
      String? savedQrFileName;
      String? capturedMultipartBody;

      final PaymentProofApi mockPaymentProofApi = PaymentProofApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: '123',
          latitude: '145',
          longitude: '145',
        ),
        client: MockClient((http.Request request) async {
          capturedMultipartBody = request.body;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Proof updated',
              'id': 17,
              'led_id': 22,
              'proof_img':
                  'https://ruralsociety.coop.in/wapp/api/uploads/rcpt_562072_1796798097.png',
            }),
            200,
          );
        }),
      );

      final PaymentQrApi mockPaymentQrApi = PaymentQrApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          if (request.method == 'GET') {
            return http.Response.bytes(<int>[1, 2, 3, 4], 200);
          }
          capturedQrParams = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Success',
              'cid': 83284898,
              'upi_id': 'ruralsocietytnkl@indianbk',
              'qr':
                  'https://ruralsociety.coop.in/wapp/uploads/qr/83284898_1796790934_984.jpeg',
              'acc_name': 'Rural Society',
              'acc_no': '8020222375',
              'ifsc': 'IDIB000K018',
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SchemeAccountDetailsScreen(
            scheme: MySchemesScreen.sampleSchemes.first,
            paymentQrApi: mockPaymentQrApi,
          ),
        ),
      );

      await tester.ensureVisible(find.text('Pay installment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pay installment'));
      await tester.pumpAndSettle();

      expect(capturedQrParams, isNotNull);
      expect(capturedQrParams!['cid'], '83284898');
      expect(capturedQrParams!['device_id'], 'test_device_123');
      expect(capturedQrParams!['lt'], '11.0168');
      expect(capturedQrParams!['ln'], '76.9558');
      expect(capturedQrParams!['type'], '2535');

      expect(find.text('Make a payment'), findsOneWidget);
      expect(find.text('Scan QR to pay'), findsOneWidget);
      expect(find.text('ruralsocietytnkl@indianbk'), findsOneWidget);
      expect(find.text('society.coop@upi'), findsNothing);

      // Expand Bank transfer details and verify live account fields from type 2535.
      await tester.ensureVisible(find.text('Bank transfer details'));
      await tester.tap(find.text('Bank transfer details'));
      await tester.pumpAndSettle();
      expect(find.text('Rural Society'), findsOneWidget);
      expect(find.text('8020222375'), findsOneWidget);
      expect(find.text('IDIB000K018'), findsOneWidget);
      expect(find.text('1245879654'), findsNothing);

      // Push SubmitPaymentProofScreen via MakePaymentScreen with mock picker,
      // and also verify Submit payment proof button navigates there.
      await tester.ensureVisible(find.text('Submit payment proof'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit payment proof'));
      await tester.pumpAndSettle();

      expect(find.text('Submit payment proof'), findsOneWidget);
      expect(find.text('Upload payment screenshot'), findsOneWidget);
      expect(find.text('Replace'), findsNothing);

      // Verify MakePaymentScreen saves downloaded QR bytes to gallery + handles proof upload.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: MakePaymentScreen(
            scheme: MySchemesScreen.sampleSchemes.first,
            receiptId: 17,
            ledId: 22,
            paymentQrApi: mockPaymentQrApi,
            paymentProofApi: mockPaymentProofApi,
            saveImageToGalleryOverride: (Uint8List bytes, String fileName) async {
              savedQrBytes = bytes;
              savedQrFileName = fileName;
              return true;
            },
            pickImageOverride: () async {
              pickCount += 1;
              return pickCount == 1
                  ? 'payment-screenshot.jpg'
                  : 'payment-screenshot-v2.jpg';
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Save QR code'));
      await tester.tap(find.text('Save QR code'));
      await tester.pumpAndSettle();
      expect(savedQrBytes, equals(Uint8List.fromList(<int>[1, 2, 3, 4])));
      expect(savedQrFileName, '83284898_1796790934_984.jpeg');
      expect(find.text('QR code saved to gallery'), findsOneWidget);

      // Wait for floating SnackBar to dismiss so Submit payment proof is unobstructed.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Submit payment proof'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit payment proof'));
      await tester.pumpAndSettle();

      // Upload screenshot -> Replace text appears.
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(find.text('payment-screenshot.jpg'), findsOneWidget);
      expect(find.text('Replace'), findsOneWidget);

      // Tap Replace -> re-uploads new screenshot.
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      expect(find.text('payment-screenshot-v2.jpg'), findsOneWidget);

      // Submit proof -> uploads via type 2536 multipart and opens center popup.
      await tester.tap(find.text('Submit for verification'));
      await tester.pumpAndSettle();
      expect(capturedMultipartBody, isNotNull);
      expect(capturedMultipartBody, contains('name="type"'));
      expect(capturedMultipartBody, contains('2536'));
      expect(capturedMultipartBody, contains('name="id"'));
      expect(capturedMultipartBody, contains('17'));
      expect(capturedMultipartBody, contains('name="led_id"'));
      expect(capturedMultipartBody, contains('22'));
      expect(capturedMultipartBody, contains('name="proof_img"'));
      expect(capturedMultipartBody, contains('payment-screenshot-v2.jpg'));

      expect(find.text('Payment proof submitted'), findsOneWidget);
      expect(find.text('Pending verification'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    },
  );

  testWidgets(
    'MySchemesScreen passes OTP uid and token to type 2532 API and renders enrolled schemes',
    (WidgetTester tester) async {
      Map<String, String>? capturedBody;

      const LoginUser loggedInUser = LoginUser(
        uid: 3,
        cid: 83284898,
        ledId: 3,
        name: 'Test Dhiwa',
        mobile: '6383332149',
        email: '',
        bid: '2',
        route: '',
        defAcc: '',
        compName: 'Rural Society',
        token: '18b809a06e4f581e17603fedbed224e2',
        deviceId: 'test_device_123',
      );

      final MySchemesApi mockApi = MySchemesApi(
        clock: () => DateTime(2026, 12, 8),
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          capturedBody = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Success',
              'led_id': 3,
              'name': 'Test Dhiwa',
              'count': 2,
              'schemes': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 4,
                  'cert_no': '2026/CERT/004',
                  'fdrd_no': '',
                  'scheme_code': 'TN/CBE/MTP/DVMSB/1001',
                  'scheme_type': 2,
                  'date': '2026-12-03',
                  'branch': '2',
                  'mem_id': 'TN/CBE/MTP/1001',
                  'fh_name': 'Sathish',
                  'contact_no': '6383332149',
                  'installment': '100000.00',
                  'period': 12,
                  'roi': '0.00',
                  'amount': '100000.00',
                  'amount_words': 'One Lakh Only',
                  'mat_date': '2027-12-03',
                },
                <String, dynamic>{
                  'id': 1,
                  'cert_no': '2026/CERT/001',
                  'fdrd_no': '',
                  'scheme_code': 'TN/CBE/MTP/SDSB/1001',
                  'scheme_type': 1,
                  'date': '2026-06-11',
                  'branch': '2',
                  'mem_id': 'TN/CBE/MTP/1001',
                  'fh_name': 'Sathish',
                  'contact_no': '6383332149',
                  'installment': '100.00',
                  'period': 12,
                  'roi': '0.00',
                  'amount': '36000.00',
                  'amount_words': 'Thirty Six Thousand Only',
                  'mat_date': '2027-06-11',
                },
              ],
            }),
            200,
          );
        }),
      );

      Map<String, String>? capturedDetailsBody;

      final SchemeDetailsApi mockDetailsApi = SchemeDetailsApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          capturedDetailsBody = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'id': 1,
              'cert_no': '2026/CERT/001',
              'scheme_code': 'TN/CBE/MTP/SDSB/1001',
              'paid_count': 1,
              'pending_count': 359,
              'error_msg': 'Next due',
              'next_due': <String, dynamic>{
                'date': '2026-06-12',
                'amount': 100,
                'paid': 0,
                'balance': '100',
                'is_overdue': true,
              },
              'balance_amount': 18000,
              'overdue_count': 180,
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MySchemesScreen(
            user: loggedInUser,
            mySchemesApi: mockApi,
            schemeDetailsApi: mockDetailsApi,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(capturedBody, isNotNull);
      expect(capturedBody!['type'], '2532');
      expect(capturedBody!['id'], '3');
      expect(capturedBody!['f_token'], '18b809a06e4f581e17603fedbed224e2');
      expect(capturedBody!['mobile'], '6383332149');
      expect(capturedBody!['cid'], '83284898');
      expect(capturedBody!['device_id'], 'test_device_123');
      expect(capturedBody!['lt'], '11.0168');
      expect(capturedBody!['ln'], '76.9558');

      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Active (2)'), findsOneWidget);
      expect(find.text('Completed (0)'), findsOneWidget);
      expect(find.text('Dhana Viruksham'), findsOneWidget);
      expect(find.text('Surabhi'), findsOneWidget);
      expect(find.text('2026/CERT/004'), findsOneWidget);
      expect(find.text('2026/CERT/001'), findsOneWidget);

      // Tapping Surabhi passes id=1 to type 2533 and binds installment/due details.
      await tester.tap(find.text('Surabhi'));
      await tester.pumpAndSettle();

      expect(capturedDetailsBody, isNotNull);
      expect(capturedDetailsBody!['type'], '2533');
      expect(capturedDetailsBody!['id'], '1');
      expect(capturedDetailsBody!['cid'], '83284898');
      expect(capturedDetailsBody!['device_id'], 'test_device_123');
      expect(capturedDetailsBody!['lt'], '11.0168');
      expect(capturedDetailsBody!['ln'], '76.9558');

      expect(find.text('Scheme Account Details'), findsOneWidget);
      expect(find.text('Daily Sharing Benefit Scheme'), findsOneWidget);
      expect(find.text('2026/CERT/001'), findsOneWidget);
      expect(find.text('Scheme Duration'), findsOneWidget);
      expect(find.text('Completed: 1'), findsOneWidget);
      expect(find.text('Remaining: 359'), findsOneWidget);
      expect(find.text('₹18,000'), findsOneWidget);
      expect(find.text('359'), findsOneWidget);
      expect(find.text('Overdue installments'), findsOneWidget);
      expect(find.text('180'), findsAtLeastNWidgets(1));
      expect(find.text('Next due'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('12 Jun 2026'), findsOneWidget);
    },
  );

  testWidgets(
    'ReceiptScreen passes scheme id to type 2534 API and opens PaymentReceiptScreen',
    (WidgetTester tester) async {
      Map<String, String>? capturedReceiptBody;

      const LoginUser loggedInUser = LoginUser(
        uid: 3,
        cid: 83284898,
        ledId: 3,
        memId: 'TN/CBE/MTP/1001',
        name: 'Test Dhiwa',
        mobile: '6383332149',
        email: '',
        bid: '2',
        route: '',
        defAcc: '',
        compName: 'Rural Society',
        token: '18b809a06e4f581e17603fedbed224e2',
        deviceId: 'test_device_123',
      );

      final ReceiptsApi mockReceiptsApi = ReceiptsApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          capturedReceiptBody = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Success',
              'id': 3,
              'cert_no': '2026/CERT/003',
              'scheme_code': 'TN/CBE/KMD/AMSB/1001',
              'count': 1,
              'total_amount': 5000,
              'receipts': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 7,
                  'app_id': 0,
                  'cid': 83284898,
                  'date': '2027-02-02',
                  'dtime': '2026-12-07 12:00:16',
                  'name': 'test (AMSB)',
                  'dep_id': '3',
                  'led_id': '9',
                  'dep_type': '',
                  'amt': '5000',
                  'p_type': '1',
                  'p_acc': '7',
                  'refer': '',
                  'bal': null,
                },
              ],
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ReceiptScreen(
            schemeId: 10,
            user: loggedInUser,
            receiptsApi: mockReceiptsApi,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(capturedReceiptBody, isNotNull);
      expect(capturedReceiptBody!['cid'], '83284898');
      expect(capturedReceiptBody!['device_id'], 'test_device_123');
      expect(capturedReceiptBody!['lt'], '11.0168');
      expect(capturedReceiptBody!['ln'], '76.9558');
      expect(capturedReceiptBody!['id'], '10');
      expect(capturedReceiptBody!['type'], '2534');

      expect(find.text('1 receipt · Total ₹5,000'), findsOneWidget);
      expect(find.text('Akshaya'), findsOneWidget);
      expect(find.text('02 Feb 2027'), findsOneWidget);
      expect(find.text('₹5,000'), findsOneWidget);
      expect(find.text('Paid · Receipt'), findsOneWidget);

      await tester.tap(find.text('Akshaya'));
      await tester.pumpAndSettle();

      expect(find.text('Payment receipt'), findsOneWidget);
      expect(find.text('₹5,000'), findsOneWidget);
      expect(find.text('Multiple Sharing Benefit Scheme'), findsOneWidget);
      expect(find.text('RCP-0007'), findsOneWidget);
      expect(find.text('2026/CERT/003'), findsOneWidget);
      expect(find.text('TN/CBE/MTP/1001'), findsOneWidget);
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('12:00 PM IST'), findsOneWidget);
      expect(
        find.text('Demo receipt with sample payment details.'),
        findsNothing,
      );
    },
  );

  test(
    'DeviceContextHelper and LoginApi fall back to default lt, ln, and device_id when location is off',
    () async {
      final DeviceContext fetched = await DeviceContextHelper.fetch();
      expect(fetched.deviceId.isNotEmpty, isTrue);
      expect(fetched.latitude, isNot('0.0'));
      expect(fetched.longitude, isNot('0.0'));
      expect(DeviceContextHelper.isValidCoordinate(fetched.latitude), isTrue);
      expect(DeviceContextHelper.isValidCoordinate(fetched.longitude), isTrue);

      Map<String, String>? sentFields;
      final LoginApi api = LoginApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: ' ',
          latitude: '0.0',
          longitude: '0',
        ),
        client: MockClient((http.Request request) async {
          sentFields = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Allow to next page',
              'user_id': 3,
              'cid': 83284898,
              'comp_name': 'RUMSA',
              'name': 'Test',
              'mobile': '6383332149',
              'otp': '123456',
              'device_id': 'unknown_device',
              'f_token': 'tok123',
            }),
            200,
          );
        }),
      );

      await api.requestOtp(mobile: '6383332149');
      expect(sentFields, isNotNull);
      expect(sentFields!['device_id'], DeviceContextHelper.defaultDeviceId);
      expect(sentFields!['lt'], DeviceContextHelper.defaultLatitude);
      expect(sentFields!['ln'], DeviceContextHelper.defaultLongitude);
    },
  );

  testWidgets(
    'Persistent session saves login on OTP verify, opens HomeScreen after Splash, and clears on Log out',
    (WidgetTester tester) async {
      String? storedSessionJson;
      final Map<int, String> storedUsersById = <int, String>{};
      Map<String, String>? capturedLogoutBody;

      final SessionStorage sessionStorage = SessionStorage(
        saveOverride: (String json) async {
          storedSessionJson = json;
          final Map<String, dynamic> decoded =
              jsonDecode(json) as Map<String, dynamic>;
          final int uid = (decoded['uid'] as num?)?.toInt() ?? 0;
          if (uid > 0) {
            storedUsersById[uid] = json;
          }
        },
        loadOverride: () async => storedSessionJson,
        loadByUserIdOverride: (int userId) async => storedUsersById[userId],
        clearOverride: () async {
          storedSessionJson = null;
        },
      );

      final HomeSchemesApi mockHomeSchemesApi = HomeSchemesApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'No schemes found',
              'name': 'Nandhini',
              'mem_id': 'TN/CBE/KMD/1005',
              'count': 0,
              'schemes': <Map<String, dynamic>>[],
            }),
            200,
          );
        }),
      );

      final ProfileApi mockProfileApi = ProfileApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Success',
              'name': 'Nandhini',
              'mem_id': 'TN/CBE/KMD/1005',
              'email': '',
              'phone': '9363218808',
              'society': 'RUMSA co-operative society ltd',
              'address': '',
              'member_since': '17 December 2026',
              'aadhar': '',
              'pan': '',
            }),
            200,
          );
        }),
      );

      final LoginApi mockLoginApi = LoginApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: 'test_device_123',
          latitude: '11.0168',
          longitude: '76.9558',
        ),
        client: MockClient((http.Request request) async {
          final String type = request.bodyFields['type'] ?? '';
          if (type == '2530') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'error': false,
                'error_msg': 'Allow to next page',
                'user_id': 23,
                'cid': 83284898,
                'comp_name': 'RUMSA co-operative society ltd',
                'name': 'Nandhini',
                'mobile': '9363218808',
                'otp': '885222',
                'device_id': 'test_device_123',
                'f_token': '391cea1dd81def7f6dc35230f09adb87',
              }),
              200,
            );
          }
          if (type == '2537') {
            capturedLogoutBody = request.bodyFields;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'error': false,
                'error_msg': 'Logout Successful',
                'type': 2537,
                'user_id': '23',
                'cid': '83284898',
                'device_id': 'test_device_123',
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'Login Successful',
              'user': <String, dynamic>{
                'uid': 23,
                'cid': 83284898,
                'led_id': 23,
                'name': 'Nandhini',
                'mem_id': 'TN/CBE/KMD/1005',
                'mobile': '9363218808',
                'email': '',
                'bid': '',
                'route': '',
                'def_acc': '',
                'comp_name': 'RUMSA co-operative society ltd',
                'token': '391cea1dd81def7f6dc35230f09adb87',
                'device_id': 'test_device_123',
              },
            }),
            200,
          );
        }),
      );

      // First launch with no saved session transitions from Splash -> LoginScreen.
      await tester.pumpWidget(
        MaterialApp(
          home: SplashScreen(
            onRequestPermissions: () async {},
            versionApi: createUpToDateVersionApi(),
            sessionStorage: sessionStorage,
            loginApi: mockLoginApi,
            homeSchemesApi: mockHomeSchemesApi,
            profileApi: mockProfileApi,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(find.text('Log In'), findsOneWidget);
      expect(storedSessionJson, isNull);

      // Complete login + OTP verification -> session & user_id profile are stored and HomeScreen opens.
      await tester.enterText(find.byType(TextField), '9363218808');
      await tester.tap(find.text('Get OTP'));
      await tester.pumpAndSettle();

      final Finder otpFields = find.byType(TextField);
      const String otpCode = '885222';
      for (int i = 0; i < 6; i++) {
        await tester.enterText(otpFields.at(i + 1), otpCode[i]);
      }
      await tester.tap(find.text('VERIFY & CONTINUE'));
      await tester.pumpAndSettle();

      expect(find.text('RUMSA CO-OPERATIVE SOCIETY LTD'), findsOneWidget);
      expect(find.text('Nandhini'), findsOneWidget);
      expect(storedSessionJson, isNotNull);

      final LoginUser? storedForId23 = await sessionStorage.loadUserById(23);
      expect(storedForId23, isNotNull);
      expect(storedForId23!.uid, 23);
      expect(storedForId23.name, 'Nandhini');
      expect(storedForId23.email, '');
      expect(storedForId23.compName, 'RUMSA co-operative society ltd');
      expect(storedForId23.memId, 'TN/CBE/KMD/1005');

      // Second launch with saved session transitions from Splash -> HomeScreen directly.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: SplashScreen(
            onRequestPermissions: () async {},
            versionApi: createUpToDateVersionApi(),
            sessionStorage: sessionStorage,
            loginApi: mockLoginApi,
            homeSchemesApi: mockHomeSchemesApi,
            profileApi: mockProfileApi,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(find.text('RUMSA CO-OPERATIVE SOCIETY LTD'), findsOneWidget);
      expect(find.text('Nandhini'), findsOneWidget);
      expect(
        find.text('Shareholder ID - TN/CBE/KMD/1005', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Log In'), findsNothing);

      // Profile binds name, email, and comp_name dynamically from API without hardcoded Akhil defaults.
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Nandhini'), findsOneWidget);
      expect(find.text('Not provided'), findsWidgets);
      expect(find.text('akil@gmail.com'), findsNothing);
      expect(find.text('ABCDE12345'), findsNothing);
      expect(find.text('1234 5678 9012'), findsNothing);
      expect(find.text('9363218808'), findsOneWidget);
      expect(find.text('RUMSA co-operative society ltd'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Tapping Log out shows centered confirmation popup; No cancels, Yes logs out.
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      expect(find.text('Are you sure to logout?'), findsOneWidget);
      expect(find.text('No'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);

      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();

      expect(find.text('Are you sure to logout?'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(capturedLogoutBody, isNull);
      expect(storedSessionJson, isNotNull);

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();

      expect(capturedLogoutBody, isNotNull);
      expect(capturedLogoutBody!['type'], '2537');
      expect(capturedLogoutBody!['cid'], '83284898');
      expect(capturedLogoutBody!['user_id'], '23');
      expect(capturedLogoutBody!['f_token'], '391cea1dd81def7f6dc35230f09adb87');
      expect(capturedLogoutBody!['device_id'], 'test_device_123');
      expect(capturedLogoutBody!['lt'], '11.0168');
      expect(capturedLogoutBody!['ln'], '76.9558');

      expect(storedSessionJson, isNull);
      expect(find.text('Log In'), findsOneWidget);
    },
  );

  testWidgets(
    'Splash screen calls type 2538 version API and blocks navigation with update dialog when update_required is true',
    (WidgetTester tester) async {
      Map<String, String>? capturedVersionBody;
      String? launchedUrl;

      final VersionApi mockVersionApi = VersionApi(
        versionLoader: () async => '1.0.1',
        deviceContextLoader: () async => const DeviceContext(
          deviceId: '123',
          latitude: '145',
          longitude: '145',
        ),
        client: MockClient((http.Request request) async {
          capturedVersionBody = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'status': 'update_required',
              'update_required': true,
              'current_version': '1.0.1',
              'latest_version': '21(1.0.0)',
              'download_url':
                  'https://play.google.com/store/apps/details?id=com.truejobs.app',
              'message': 'Need to update app',
              'uid': '',
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SplashScreen(
            onRequestPermissions: () async {},
            sessionStorage: SessionStorage(loadOverride: () async => null),
            versionApi: mockVersionApi,
            onLaunchUpdateUrl: (String url) async {
              launchedUrl = url;
              return true;
            },
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(capturedVersionBody, isNotNull);
      expect(capturedVersionBody!['type'], '2538');
      expect(capturedVersionBody!['cid'], '83284898');
      expect(capturedVersionBody!['lt'], '145');
      expect(capturedVersionBody!['ln'], '145');
      expect(capturedVersionBody!['device_id'], '123');
      expect(capturedVersionBody!['version'], '1.0.1');

      expect(find.text('Log In'), findsNothing);
      expect(find.text('Update Available'), findsOneWidget);
      expect(find.text('Need to update app'), findsOneWidget);
      expect(find.text('Current: 1.0.1'), findsOneWidget);
      expect(find.text('Latest: 21(1.0.0)'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);

      await tester.tap(find.text('Update Now'));
      await tester.pumpAndSettle();
      expect(
        launchedUrl,
        'https://play.google.com/store/apps/details?id=com.truejobs.app',
      );
    },
  );

  testWidgets(
    'Tapping Certificate opens CertificatesScreen, binds type 2529 API, renders Share Certification image, Shareholder details, Download & Share',
    (WidgetTester tester) async {
      Map<String, String>? capturedCertBody;
      final Uint8List validPngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );
      final Uint8List fakePdfBytes = Uint8List.fromList(
        '%PDF-1.7\n1 0 obj<<>>endobj\n%%EOF'.codeUnits,
      );
      bool pdfRendererCalled = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('com.societyshareholder.app/certificate'),
        (MethodCall call) async {
          if (call.method == 'renderPdfPages') {
            pdfRendererCalled = true;
            return <Uint8List>[validPngBytes];
          }
          return null;
        },
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          const MethodChannel('com.societyshareholder.app/certificate'),
          null,
        ),
      );

      final ShareCertificateApi mockCertApi = ShareCertificateApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: '13',
          latitude: '11',
          longitude: '11',
        ),
        client: MockClient((http.Request request) async {
          if (request.url.toString() == ShareCertificateApi.baseUrl) {
            capturedCertBody =
                Uri.splitQueryString(request.body);
            return http.Response(
              jsonEncode(<String, dynamic>{
                'error': false,
                'message': 'Data fetched successfully',
                'led_id': 1,
                'mem_id': 'TN/CBE/KMD/1001',
                'name': 'Bharathi',
                'mobile': '8778248719',
                'print_url':
                    'https://ruralsociety.coop.in/wapp/api/print/share_certificate_print.php?cid=83284898&id=1',
              }),
              200,
            );
          }
          if (request.url.toString().contains('share_certificate_print.php')) {
            return http.Response.bytes(
              fakePdfBytes,
              200,
              headers: const <String, String>{
                'content-type': 'application/pdf',
              },
            );
          }
          return http.Response('Not found', 404);
        }),
      );

      const LoginUser loggedInUser = LoginUser(
        uid: 1,
        cid: 83284898,
        ledId: 1,
        memId: 'TN/CBE/KMD/1001',
        name: 'Bharathi',
        mobile: '8778248719',
        email: '',
        bid: '',
        route: '',
        defAcc: '',
        compName: 'RUMSA',
        token: 'tok123',
        deviceId: '13',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            user: loggedInUser,
            homeSchemesApi: HomeSchemesApi(
              deviceContextLoader: () async => const DeviceContext(
                deviceId: '13',
                latitude: '11',
                longitude: '11',
              ),
              client: MockClient((http.Request request) async {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'error': false,
                    'error_msg': 'No schemes found',
                    'name': 'Bharathi',
                    'mem_id': 'TN/CBE/KMD/1001',
                    'count': 0,
                    'schemes': <Map<String, dynamic>>[],
                  }),
                  200,
                );
              }),
            ),
            certificateApi: mockCertApi,
          ),
        ),
      );

      await tester.ensureVisible(find.text('Certificate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Certificate'));
      await tester.pumpAndSettle();

      expect(capturedCertBody, isNotNull);
      expect(capturedCertBody!['type'], '2529');
      expect(capturedCertBody!['cid'], '83284898');
      expect(capturedCertBody!['mem_id'], 'TN/CBE/KMD/1001');
      expect(capturedCertBody!['device_id'], '13');
      expect(capturedCertBody!['lt'], '11');
      expect(capturedCertBody!['ln'], '11');

      expect(find.byType(CertificatesScreen), findsOneWidget);
      expect(find.text('Share Certification'), findsNothing);
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Shareholder Certificate'), findsOneWidget);
      expect(find.text('Verified Society Membership Record'), findsNothing);
      expect(find.text('Ledger ID'), findsNothing);
      expect(find.text('Open Print Certificate'), findsNothing);
      expect(find.text('View Certificate'), findsOneWidget);
      expect(find.text('Bharathi'), findsOneWidget);
      expect(find.text('TN/CBE/KMD/1001'), findsOneWidget);
      expect(find.text('8778248719'), findsOneWidget);

      String? openedCertUrl;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('com.societyshareholder.app/app_info'),
        (MethodCall call) async {
          if (call.method == 'getAppVersion') return '1.0.0';
          if (call.method == 'openUrl') {
            openedCertUrl =
                (call.arguments as Map<dynamic, dynamic>)['url'] as String?;
            return true;
          }
          return true;
        },
      );

      await tester.ensureVisible(find.text('View Certificate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Certificate'));
      await tester.pumpAndSettle();
      expect(
        openedCertUrl,
        'https://ruralsociety.coop.in/wapp/api/print/share_certificate_print.php?cid=83284898&id=1',
      );
      expect(pdfRendererCalled, isTrue);

      // Verify Download and Share overrides work cleanly.
      Uint8List? downloadedBytes;
      String? downloadedFileName;
      ShareCertificateResponse? sharedCert;

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: CertificatesScreen(
            user: loggedInUser,
            certificateApi: mockCertApi,
            downloadCertificateOverride: (Uint8List bytes, String name) async {
              downloadedBytes = bytes;
              downloadedFileName = name;
              return true;
            },
            shareCertificateOverride: (
              Uint8List? bytes,
              ShareCertificateResponse cert,
            ) async {
              sharedCert = cert;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Download'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Download')).dy,
        greaterThan(tester.getTopLeft(find.text('View Certificate')).dy),
      );
      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(downloadedBytes, validPngBytes);
      expect(downloadedFileName, 'shareholder_certificate_TN_CBE_KMD_1001.png');
      expect(find.text('Certificate downloaded to gallery'), findsOneWidget);

      await tester.ensureVisible(find.text('Share'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(sharedCert?.memId, 'TN/CBE/KMD/1001');
      expect(sharedCert?.name, 'Bharathi');
    },
  );

  testWidgets(
    'AppBottomNavBar appears and navigates across Home, My Schemes, Receipts, and Profile screens',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: HomeScreen()),
      );

      // HomeScreen shows the shared floating bottom navigation bar.
      expect(find.byType(AppBottomNavBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Home'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('My Schemes'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Receipts'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Profile'),
        ),
        findsOneWidget,
      );

      // Navigate to MySchemesScreen via bottom nav bar.
      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('My Schemes'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MySchemesScreen), findsOneWidget);
      expect(find.byType(AppBottomNavBar), findsOneWidget);

      // Switch to ReceiptScreen via bottom nav bar.
      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Receipts'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptScreen), findsOneWidget);
      expect(find.byType(AppBottomNavBar), findsOneWidget);

      // Switch to ProfileScreen via bottom nav bar.
      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.byType(AppBottomNavBar), findsOneWidget);

      // Return to HomeScreen via Home tab in bottom nav bar.
      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Home'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(AppBottomNavBar), findsOneWidget);
    },
  );

  testWidgets(
    'Tapping Scheme Statement opens StatementScreen and tapping statement opens StatementLedgerScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SchemeAccountDetailsScreen(
            scheme: MySchemesScreen.sampleSchemes.first,
          ),
        ),
      );

      await tester.tap(find.text('Scheme\nStatement'));
      await tester.pumpAndSettle();

      expect(find.byType(StatementScreen), findsOneWidget);
      expect(find.text('Statement'), findsOneWidget);
      expect(find.text('Scheme Name'), findsOneWidget);
      expect(find.text('Shareholder Name'), findsOneWidget);
      expect(find.text('Deposit ID'), findsOneWidget);
      expect(find.text('Matching statement'), findsOneWidget);
      expect(find.text('AKS-000142 · 05 Jan 2027'), findsOneWidget);
      expect(
        find.text('Akshaya Multiple Sharing Benefit Scheme'),
        findsWidgets,
      );

      // Search with unmatched Date displays empty message; Clear restores it.
      await tester.enterText(find.byType(TextField).last, '01-01-1995');
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(find.text('No matching statements found'), findsOneWidget);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('AKS-000142 · 05 Jan 2027'), findsOneWidget);

      // Tapping Matching statement card opens StatementLedgerScreen.
      await tester.tap(find.text('AKS-000142 · 05 Jan 2027'));
      await tester.pumpAndSettle();

      expect(find.byType(StatementLedgerScreen), findsOneWidget);
      expect(find.text('S.NO'), findsOneWidget);
      expect(find.text('DATE'), findsOneWidget);
      expect(find.text('TYPE'), findsOneWidget);
      expect(find.text('DEBIT'), findsOneWidget);
      expect(find.text('CREDIT'), findsOneWidget);
      expect(find.text('BALANCE'), findsOneWidget);
      expect(find.text('Copy Statement Reference'), findsOneWidget);

      String? copiedClipboardText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
        MethodCall call,
      ) async {
        if (call.method == 'Clipboard.setData') {
          copiedClipboardText =
              (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.tap(find.text('Copy Statement Reference'));
      await tester.pumpAndSettle();
      expect(copiedClipboardText, isNotNull);
      expect(copiedClipboardText, contains('AKS-000142'));
      expect(find.text('Statement reference copied'), findsOneWidget);
    },
  );

  testWidgets(
    'LoginScreen Terms and Conditions & Privacy Policy links open full screens',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: LoginScreen()),
      );

      await tester.ensureVisible(find.text('Terms and Conditions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terms and Conditions'));
      await tester.pumpAndSettle();

      expect(find.byType(TermsAndConditionsScreen), findsOneWidget);
      expect(find.text('Member Agreement'), findsOneWidget);
      expect(find.text('1. Account Access & Eligibility'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Privacy Policy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Privacy Policy'));
      await tester.pumpAndSettle();

      expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
      expect(find.text('Data Protection'), findsOneWidget);
      expect(find.text('1. Information We Collect'), findsOneWidget);
    },
  );

  testWidgets(
    'Demo account 9876543210 with OTP 123456 works without permissions or network',
    (WidgetTester tester) async {
      DemoAccountHelper.isDemoSession = false;
      Future<DeviceContext> throwingDeviceLoader() async {
        throw StateError('Location and device permissions unavailable');
      }

      final MockClient failingClient = MockClient((http.Request request) async {
        throw StateError('Network/CORS blocked');
      });

      final LoginApi demoLoginApi = LoginApi(
        client: failingClient,
        deviceContextLoader: throwingDeviceLoader,
      );
      final MySchemesApi demoMySchemesApi = MySchemesApi(
        client: failingClient,
        deviceContextLoader: throwingDeviceLoader,
      );
      final SchemeDetailsApi demoDetailsApi = SchemeDetailsApi(
        client: failingClient,
        deviceContextLoader: throwingDeviceLoader,
      );
      final ReceiptsApi demoReceiptsApi = ReceiptsApi(
        client: failingClient,
        deviceContextLoader: throwingDeviceLoader,
      );
      final PaymentQrApi demoQrApi = PaymentQrApi(
        client: failingClient,
        deviceContextLoader: throwingDeviceLoader,
      );
      final PaymentProofApi demoProofApi = PaymentProofApi(
        client: failingClient,
        deviceContextLoader: throwingDeviceLoader,
      );
      final ShareCertificateApi demoCertApi = ShareCertificateApi(
        client: failingClient,
        deviceContextLoader: throwingDeviceLoader,
      );
      final SchemeApi demoSchemeApi = SchemeApi(client: failingClient);

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            loginApi: demoLoginApi,
            sessionStorage: SessionStorage(
              saveOverride: (_) async {},
              loadOverride: () async => null,
              clearOverride: () async {},
            ),
            mySchemesApi: demoMySchemesApi,
            schemeDetailsApi: demoDetailsApi,
            receiptsApi: demoReceiptsApi,
            paymentQrApi: demoQrApi,
            paymentProofApi: demoProofApi,
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.tap(find.text('Get OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Verify OTP'), findsOneWidget);

      final Finder otpFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      expect(otpFields, findsNWidgets(6));

      // Wrong OTP is rejected.
      for (int i = 0; i < 6; i++) {
        await tester.enterText(otpFields.at(i), '0');
      }
      await tester.tap(find.text('VERIFY & CONTINUE'));
      await tester.pumpAndSettle();
      expect(find.text('Invalid OTP. Please enter 123456.'), findsOneWidget);

      // Correct demo OTP 123456 logs in cleanly.
      const String otp = '123456';
      for (int i = 0; i < otp.length; i++) {
        await tester.enterText(otpFields.at(i), otp[i]);
      }
      await tester.tap(find.text('VERIFY & CONTINUE'));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Demo Shareholder'), findsOneWidget);
      expect(
        find.text('Shareholder ID - TN/CBE/DEMO/1001', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Select Schemes'), findsNothing);
      expect(find.text('Scheme Balance'), findsNothing);
      expect(find.text('View Scheme Details'), findsNothing);
      expect(find.text('Receipt'), findsOneWidget);
      expect(find.text('Information'), findsOneWidget);
      expect(find.text('Complaint'), findsOneWidget);
      expect(find.text('My\nSchemes'), findsNothing);
      expect(find.text('Society\nSchemes'), findsNothing);
      expect(find.text('Certificate'), findsNothing);

      // Open side drawer: Explore Schemes is hidden for 9876543210.
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      expect(find.text('Explore Schemes'), findsNothing);
      expect(find.text('My Profile'), findsOneWidget);
      await tester.tap(find.byTooltip('Close menu'));
      await tester.pumpAndSettle();
      expect(find.byType(AppBottomNavBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('My Schemes'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Receipts'),
        ),
        findsOneWidget,
      );
      expect(DemoAccountHelper.isDemoSession, isTrue);

      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.text('Receipts'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptScreen), findsOneWidget);
      expect(find.text('No receipts found'), findsOneWidget);

      final LoginUser demoUser = DemoAccountHelper.demoVerifyResponse(
        cid: LoginApi.defaultCid,
      ).user;

      final List<MySchemeAccount> schemes =
          await demoMySchemesApi.fetchMySchemeAccounts(user: demoUser);
      expect(schemes, hasLength(2));

      final SchemeAccountDetailsResponse details =
          await demoDetailsApi.fetchDetails(schemeId: 1, user: demoUser);
      expect(details.paidCount, 4);

      final SchemeReceiptsResponse receipts =
          await demoReceiptsApi.fetchSchemeReceipts(
        schemeId: 1,
        user: demoUser,
      );
      expect(receipts.receipts, isEmpty);

      final PaymentQrResponse qr =
          await demoQrApi.fetchPaymentQr(user: demoUser);
      expect(qr.upiId, 'ruralsocietytnkl@indianbk');

      final PaymentProofResponse proof = await demoProofApi.uploadProof(
        id: 101,
        ledId: demoUser.ledId,
        imageBytes: Uint8List.fromList(<int>[1, 2, 3]),
        fileName: 'proof.png',
        user: demoUser,
      );
      expect(proof.error, isFalse);

      final ShareCertificateResponse cert =
          await demoCertApi.fetchShareCertificate(user: demoUser);
      expect(cert.memId, DemoAccountHelper.demoMemId);

      final List<SchemeModel> societySchemes =
          await demoSchemeApi.fetchSchemes();
      expect(societySchemes, isNotEmpty);

      final LoginLogoutResponse logoutRes =
          await demoLoginApi.logout(user: demoUser);
      expect(logoutRes.error, isFalse);
      expect(DemoAccountHelper.isDemoSession, isFalse);
    },
  );

  testWidgets(
    'LoginScreen background image stays full-height when keyboard opens',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) {
            final MediaQueryData mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
              child: child!,
            );
          },
          home: const LoginScreen(),
        ),
      );

      final Scaffold scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.resizeToAvoidBottomInset, isFalse);

      final Finder bgFinder = find.byWidgetPredicate(
        (Widget w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == 'assets/images/splash_bg.jpg',
      );
      expect(bgFinder, findsOneWidget);
      expect(
        tester.getSize(bgFinder).height,
        tester.getSize(find.byType(Scaffold)).height,
      );
    },
  );

  testWidgets(
    'HomeScreen maps Member not found / empty type 2543 response to Schemes not found and 0 balance',
    (WidgetTester tester) async {
      const LoginUser user27 = LoginUser(
        uid: 27,
        cid: 83284898,
        ledId: 27,
        memId: 'TN/CBE/KMD/1004',
        name: 'Test',
        mobile: '9999999999',
        email: '',
        bid: '',
        route: '',
        defAcc: '',
        compName: 'RUMSA co-operative society ltd',
        token: 'tok27',
        deviceId: '13',
      );

      final HomeSchemesApi memberNotFoundApi = HomeSchemesApi(
        deviceContextLoader: () async => const DeviceContext(
          deviceId: '13',
          latitude: '11',
          longitude: '11',
        ),
        client: MockClient((http.Request request) async {
          expect(request.bodyFields['type'], '2543');
          expect(request.bodyFields['id'], '27');
          expect(request.bodyFields['cid'], '83284898');
          expect(request.bodyFields['device_id'], '13');
          expect(request.bodyFields['lt'], '11');
          expect(request.bodyFields['ln'], '11');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': true,
              'error_msg': 'Member not found',
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            user: user27,
            homeSchemesApi: memberNotFoundApi,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select Schemes'), findsOneWidget);
      expect(find.text('Schemes not found'), findsOneWidget);
      expect(find.text('Member not found'), findsNothing);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('View Scheme Details'), findsNothing);
    },
  );

  testWidgets(
    'Empty/not-found errors map cleanly across MySchemesScreen, CertificatesScreen, and ReceiptScreen',
    (WidgetTester tester) async {
      const LoginUser member = LoginUser(
        uid: 27,
        cid: 83284898,
        ledId: 27,
        memId: 'TN/CBE/KMD/1004',
        name: 'Test',
        mobile: '9999999999',
        email: '',
        bid: '',
        route: '',
        defAcc: '',
        compName: 'RUMSA co-operative society ltd',
        token: 'tok27',
        deviceId: '13',
      );
      Future<DeviceContext> ctxLoader() async => const DeviceContext(
            deviceId: '13',
            latitude: '11',
            longitude: '11',
          );

      // 1. MySchemesScreen: Account not found -> Schemes not found
      await tester.pumpWidget(
        MaterialApp(
          home: MySchemesScreen(
            user: member,
            mySchemesApi: MySchemesApi(
              deviceContextLoader: ctxLoader,
              client: MockClient((http.Request request) async {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'error': true,
                    'error_msg': 'Account not found',
                  }),
                  200,
                );
              }),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Schemes not found'), findsOneWidget);
      expect(find.text('Account not found'), findsNothing);

      // 2. CertificatesScreen: Invalid mem_id -> Certificate not found
      await tester.pumpWidget(
        MaterialApp(
          home: CertificatesScreen(
            user: member,
            certificateApi: ShareCertificateApi(
              deviceContextLoader: ctxLoader,
              client: MockClient((http.Request request) async {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'error': true,
                    'message': 'Invalid mem_id',
                  }),
                  200,
                );
              }),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Certificate not found'), findsOneWidget);
      expect(find.text('Invalid mem_id'), findsNothing);

      // 3. ReceiptScreen: Account not found -> Receipt not found
      await tester.pumpWidget(
        MaterialApp(
          home: ReceiptScreen(
            user: member,
            schemeId: 10,
            receiptsApi: ReceiptsApi(
              deviceContextLoader: ctxLoader,
              client: MockClient((http.Request request) async {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'error': true,
                    'error_msg': 'Account not found',
                  }),
                  200,
                );
              }),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Receipt not found'), findsOneWidget);
      expect(find.text('Account not found'), findsNothing);
    },
  );

  testWidgets(
    'StatementScreen binds type 2542 API passing scheme id (deposit_id) and displays 12-row ledger',
    (WidgetTester tester) async {
      const LoginUser member = LoginUser(
        uid: 28,
        cid: 83284898,
        ledId: 28,
        memId: 'TN/TRP/UDT/1001',
        name: 'Test Bharathi',
        mobile: '8778248719',
        email: '',
        bid: '',
        route: '',
        defAcc: '',
        compName: 'RUMSA co-operative society ltd',
        token: 'tok28',
        deviceId: '123',
      );
      Future<DeviceContext> ctxLoader() async => const DeviceContext(
            deviceId: '123',
            latitude: '145',
            longitude: '145',
          );

      final MySchemeAccount scheme10 = CustomerSchemeItem.fromJson(
        <String, dynamic>{
          'id': 10,
          'cert_no': '2026/CERT/006',
          'fdrd_no': '',
          'scheme_code': 'TN/TRP/UDT/AMSB/1001',
          'scheme_type': 1,
          'date': '2009-09-09',
          'branch': '5',
          'mem_id': 'TN/TRP/UDT/1001',
          'fh_name': '',
          'contact_no': '8778248719',
          'installment': '1000.00',
          'period': 12,
          'roi': '0.00',
          'amount': '12000.00',
          'amount_words': 'Twelve Thousand Only',
          'mat_date': '2010-09-09',
        },
      ).toMySchemeAccount(now: DateTime(2026, 12, 17));

      final List<Map<String, dynamic>> sampleRows = List<Map<String, dynamic>>.generate(
        12,
        (int index) => <String, dynamic>{
          'sno': index + 1,
          'date': '09-${(index + 1).toString().padLeft(2, '0')}-2010',
          'type': 'Installment Due',
          'due_no': index + 1,
          'debit': 1000,
          'credit': 0,
          'balance': (index + 1) * 1000,
        },
      );

      Map<String, String>? capturedStatementBody;
      final StatementApi mockStatementApi = StatementApi(
        deviceContextLoader: ctxLoader,
        client: MockClient((http.Request request) async {
          capturedStatementBody = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'status': 'success',
              'company': <String, dynamic>{
                'name': 'RUMSA co-operative society ltd',
                'address': 'KARAMADAI',
                'phone': '9894777877',
                'location': 'KARAMADAI, 9894777877',
              },
              'date': '17-12-2026',
              'statements': <Map<String, dynamic>>[
                <String, dynamic>{
                  'deposit_row_id': 10,
                  'member_name': 'TEST BHARATHI',
                  'address': '',
                  'shareholder_id': 'TN/TRP/UDT/1001',
                  'deposit_id': '2026/CERT/006',
                  'scheme': 'Akshaya Multiple Sharing Benifit Scheme',
                  'scheme_code': 'TN/TRP/UDT/AMSB/1001',
                  'mobile': '8778248719',
                  'cd_date': '09-09-2009',
                  'td_date': '09-09-2010',
                  'running_balance': 12000,
                  'installment': 1000,
                  'pay_type': 'Monthly',
                  'tenure_years': '1',
                  'total_deposit': 12000,
                  'maturity_amount': 12750,
                  'total_rows': 12,
                  'rows': sampleRows,
                  'total_debit': 12000,
                  'total_credit': 0,
                },
              ],
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StatementScreen(
            scheme: scheme10,
            user: member,
            statementApi: mockStatementApi,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(capturedStatementBody, isNotNull);
      expect(capturedStatementBody!['type'], '2542');
      expect(capturedStatementBody!['action'], 'statement');
      expect(capturedStatementBody!['deposit_id'], '10');
      expect(capturedStatementBody!['cid'], '83284898');

      expect(find.text('2026/CERT/006 · 17-12-2026'), findsOneWidget);
      expect(
        find.text('Akshaya Multiple Sharing Benifit Scheme'),
        findsWidgets,
      );
      expect(find.text('TEST BHARATHI'), findsOneWidget);
      expect(find.text('09-09-2009'), findsOneWidget);
      expect(find.text('Running balance: ₹12,000'), findsOneWidget);

      // Scheme Name, Shareholder Name, and Deposit ID are pre-filled and read-only; only Date is editable.
      final List<TextField> statementFields =
          tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(statementFields, hasLength(4));
      expect(statementFields[0].readOnly, isTrue);
      expect(statementFields[1].readOnly, isTrue);
      expect(statementFields[2].readOnly, isTrue);
      expect(statementFields[3].readOnly, isFalse);

      // Opening calendar picker allows dates from 1990 up to today.
      await tester.tap(find.byTooltip('Select date'));
      await tester.pumpAndSettle();
      final CalendarDatePicker picker =
          tester.widget<CalendarDatePicker>(find.byType(CalendarDatePicker));
      expect(picker.firstDate, DateTime(1990, 1, 1));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Filtering by an installment row date shows matching rows; Clear restores all 12 rows.
      await tester.enterText(find.byType(TextField).last, '09-02-2010');
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2026/CERT/006 · 17-12-2026'));
      await tester.pumpAndSettle();
      expect(find.text('Due - 2'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      // Scheme Name and Shareholder Name remain pre-filled after Clear.
      expect(find.text('TEST BHARATHI'), findsOneWidget);

      await tester.tap(find.text('2026/CERT/006 · 17-12-2026'));
      await tester.pumpAndSettle();

      expect(find.byType(StatementLedgerScreen), findsOneWidget);
      expect(find.text('Due - 1'), findsOneWidget);
      expect(find.text('Sum'), findsNothing);
      expect(find.text('12 rows'), findsNothing);
      expect(find.text('Total'), findsOneWidget);
      expect(find.text('₹12,000'), findsWidgets);
    },
  );

  testWidgets(
    'ProfileScreen binds type 2544 select and type 2545 edit for name, email, and address only',
    (WidgetTester tester) async {
      const LoginUser user28 = LoginUser(
        uid: 28,
        cid: 83284898,
        ledId: 28,
        memId: 'TN/TRP/UDT/1001',
        name: 'Test Bharathi',
        mobile: '8778248719',
        email: '',
        bid: '',
        route: '',
        defAcc: '',
        compName: 'RUMSA co-operative society ltd',
        token: 'tok28',
        deviceId: '13',
      );
      Future<DeviceContext> ctxLoader() async => const DeviceContext(
            deviceId: '13',
            latitude: '11',
            longitude: '11',
          );

      Map<String, String>? capturedSelectBody;
      Map<String, String>? capturedEditBody;
      String? savedSessionJson;

      final ProfileApi mockProfileApi = ProfileApi(
        deviceContextLoader: ctxLoader,
        client: MockClient((http.Request request) async {
          final String type = request.bodyFields['type'] ?? '';
          if (type == '2544') {
            capturedSelectBody = request.bodyFields;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'error': false,
                'error_msg': 'Success',
                'name': 'Test Bharathi',
                'mem_id': 'TN/TRP/UDT/1001',
                'email': '',
                'phone': '8778248719',
                'society': 'RUMSA co-operative society ltd',
                'address': '',
                'member_since': '17 December 2026',
                'aadhar': '',
                'pan': '',
              }),
              200,
            );
          }
          if (type == '2545') {
            capturedEditBody = request.bodyFields;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'error': false,
                'error_msg': 'Profile updated successfully',
                'name': 'Test Bharathi',
                'email': 'bharathi@gmail.com',
                'address': '9/250, Krishna Nagar, Irugur',
              }),
              200,
            );
          }
          return http.Response('Not found', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            user: user28,
            profileApi: mockProfileApi,
            sessionStorage: SessionStorage(
              saveOverride: (String json) async {
                savedSessionJson = json;
              },
              loadOverride: () async => savedSessionJson,
              clearOverride: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify type 2544 select request and UI binding.
      expect(capturedSelectBody, isNotNull);
      expect(capturedSelectBody!['type'], '2544');
      expect(capturedSelectBody!['id'], '28');
      expect(capturedSelectBody!['cid'], '83284898');
      expect(capturedSelectBody!['device_id'], '13');
      expect(capturedSelectBody!['lt'], '11');
      expect(capturedSelectBody!['ln'], '11');

      expect(find.text('Test Bharathi'), findsOneWidget);
      expect(
        find.text('Shareholder ID - TN/TRP/UDT/1001', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('8778248719'), findsOneWidget);
      expect(find.text('RUMSA co-operative society ltd'), findsOneWidget);
      expect(find.text('17 December 2026'), findsOneWidget);
      expect(find.text('Not provided'), findsNWidgets(4));
      expect(find.text('Active Member'), findsOneWidget);
      expect(find.text('Contact details'), findsOneWidget);
      expect(find.text('Account shortcuts'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);

      // Open Edit bottom sheet: only Name, Email, Address fields are editable.
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3));

      await tester.enterText(find.byType(TextField).at(0), 'Test Bharathi');
      await tester.enterText(
        find.byType(TextField).at(1),
        'bharathi@gmail.com',
      );
      await tester.enterText(
        find.byType(TextField).at(2),
        '9/250, Krishna Nagar, Irugur',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      // Verify type 2545 edit request and updated UI + session.
      expect(capturedEditBody, isNotNull);
      expect(capturedEditBody!['type'], '2545');
      expect(capturedEditBody!['id'], '28');
      expect(capturedEditBody!['cid'], '83284898');
      expect(capturedEditBody!['name'], 'Test Bharathi');
      expect(capturedEditBody!['email'], 'bharathi@gmail.com');
      expect(capturedEditBody!['address'], '9/250, Krishna Nagar, Irugur');

      expect(find.text('Profile updated successfully'), findsOneWidget);
      expect(find.text('bharathi@gmail.com'), findsOneWidget);
      expect(find.text('9/250, Krishna Nagar, Irugur'), findsOneWidget);
      expect(savedSessionJson, contains('bharathi@gmail.com'));
    },
  );

  testWidgets(
    'Side menu Log out calls type 2537 API and navigates to LoginScreen even when token already logged out',
    (WidgetTester tester) async {
      const LoginUser user13 = LoginUser(
        uid: 13,
        cid: 83284898,
        ledId: 13,
        memId: 'TN/CBE/KMD/1013',
        name: 'Member 13',
        mobile: '9876543211',
        email: '',
        bid: '',
        route: '',
        defAcc: '',
        compName: 'RUMSA co-operative society ltd',
        token: '67ca7b87e1fd426e01e9f18d3dfd93b8',
        deviceId: '123',
      );
      Future<DeviceContext> ctxLoader() async => const DeviceContext(
            deviceId: '123',
            latitude: '145',
            longitude: '145',
          );

      Map<String, String>? capturedLogoutBody;
      bool cleared = false;

      final LoginApi logoutApi = LoginApi(
        deviceContextLoader: ctxLoader,
        client: MockClient((http.Request request) async {
          capturedLogoutBody = request.bodyFields;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': true,
              'error_msg': 'Invalid token or already logged out',
            }),
            200,
          );
        }),
      );

      final HomeSchemesApi emptyHomeApi = HomeSchemesApi(
        deviceContextLoader: ctxLoader,
        client: MockClient((http.Request request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': false,
              'error_msg': 'No schemes found',
              'name': 'Member 13',
              'mem_id': 'TN/CBE/KMD/1013',
              'count': 0,
              'schemes': <Map<String, dynamic>>[],
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            user: user13,
            loginApi: logoutApi,
            homeSchemesApi: emptyHomeApi,
            sessionStorage: SessionStorage(
              saveOverride: (_) async {},
              loadOverride: () async => jsonEncode(user13.toJson()),
              clearOverride: () async {
                cleared = true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      expect(find.text('Are you sure to logout?'), findsOneWidget);
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();

      expect(capturedLogoutBody, isNotNull);
      expect(capturedLogoutBody!['type'], '2537');
      expect(capturedLogoutBody!['cid'], '83284898');
      expect(capturedLogoutBody!['lt'], '145');
      expect(capturedLogoutBody!['ln'], '145');
      expect(capturedLogoutBody!['device_id'], '123');
      expect(capturedLogoutBody!['user_id'], '13');
      expect(
        capturedLogoutBody!['f_token'],
        '67ca7b87e1fd426e01e9f18d3dfd93b8',
      );
      expect(cleared, isTrue);
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Help & Support screen renders desk hero, direct contact, FAQs, and support request form',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: HomeScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help & Support'));
      await tester.pumpAndSettle();

      expect(find.byType(HelpSupportScreen), findsOneWidget);
      expect(find.text('Help & Support'), findsOneWidget);
      expect(find.text('How can we help?'), findsOneWidget);
      expect(find.text('Direct contact'), findsOneWidget);
      expect(find.text('1800 425 8910'), findsOneWidget);
      expect(find.text('support@rumsacsl.org'), findsOneWidget);
      expect(find.text('Common questions'), findsOneWidget);
      expect(find.text('Open Certificates'), findsOneWidget);
      expect(find.text('Raise a support request'), findsOneWidget);

      await tester.ensureVisible(find.text('Send support request'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'Need verification for receipt #101',
      );
      await tester.tap(find.text('Send support request'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Support request submitted (Payment verification'),
        findsOneWidget,
      );
    },
  );
}
