import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/share_certificate_api.dart';
import 'package:society_customer_app/api_service/version_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/login/login.dart';

class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({
    super.key,
    this.user,
    this.certificateApi,
    this.renderCertificateImageOverride,
    this.downloadCertificateOverride,
    this.shareCertificateOverride,
    this.onOpenUrlOverride,
  });

  final LoginUser? user;
  final ShareCertificateApi? certificateApi;
  final Future<Uint8List?> Function(String printUrl)?
      renderCertificateImageOverride;
  final Future<bool> Function(Uint8List bytes, String fileName)?
      downloadCertificateOverride;
  final Future<bool> Function(
    Uint8List? bytes,
    ShareCertificateResponse cert,
  )? shareCertificateOverride;
  final Future<bool> Function(String url)? onOpenUrlOverride;

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends State<CertificatesScreen> {
  static const MethodChannel _galleryChannel = MethodChannel(
    'com.societyshareholder.app/gallery',
  );

  late final ShareCertificateApi _api;

  bool _isLoading = true;
  bool _isDownloading = false;
  bool _isSharing = false;
  String? _errorMessage;
  ShareCertificateResponse? _certificate;
  List<Uint8List> _pageImages = const <Uint8List>[];
  Uint8List? _pdfBytes;

  @override
  void initState() {
    super.initState();
    _api = widget.certificateApi ?? ShareCertificateApi();
    _loadCertificate();
  }

  Future<void> _loadCertificate() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _pageImages = const <Uint8List>[];
      _pdfBytes = null;
    });

    try {
      final ShareCertificateResponse response =
          await _api.fetchShareCertificate(user: widget.user);
      if (!mounted) return;
      setState(() {
        _certificate = response;
        _isLoading = false;
      });

      if (response.printUrl.isNotEmpty) {
        await _loadCertificatePreview(response.printUrl);
      }
    } on ShareCertificateApiException catch (error) {
      if (!mounted) return;
      final String lowerMsg = error.message.toLowerCase();
      final String resolvedMessage = (lowerMsg.contains('invalid mem_id') ||
              lowerMsg.contains('invalid mem id') ||
              lowerMsg.contains('member not found') ||
              lowerMsg.contains('account not found'))
          ? 'Certificate not found'
          : error.message;
      setState(() {
        _isLoading = false;
        _errorMessage = resolvedMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load shareholder certificate.';
      });
    }
  }

  Future<void> _loadCertificatePreview(String printUrl) async {
    try {
      if (widget.renderCertificateImageOverride != null) {
        final Uint8List? bytes =
            await widget.renderCertificateImageOverride!(printUrl);
        if (!mounted) return;
        setState(() {
          _pageImages = (bytes != null && bytes.isNotEmpty)
              ? <Uint8List>[bytes]
              : const <Uint8List>[];
        });
        return;
      }

      final CertificateDownloadPayload payload =
          await _api.fetchCertificateDownloadPayload(printUrl);
      if (!mounted) return;
      setState(() {
        _pageImages = payload.pageImages;
        _pdfBytes = payload.pdfBytes;
      });
    } catch (_) {
    }
  }

  Future<CertificateDownloadPayload> _resolveDownloadPayload(
    ShareCertificateResponse cert,
  ) async {
    if (_pageImages.isNotEmpty || (_pdfBytes != null && _pdfBytes!.isNotEmpty)) {
      return CertificateDownloadPayload(
        pageImages: _pageImages,
        pdfBytes: _pdfBytes,
      );
    }
    if (cert.printUrl.isNotEmpty) {
      await _loadCertificatePreview(cert.printUrl);
      return CertificateDownloadPayload(
        pageImages: _pageImages,
        pdfBytes: _pdfBytes,
      );
    }
    return const CertificateDownloadPayload();
  }

  String _certificateFileName(
    ShareCertificateResponse cert, {
    String extension = 'png',
  }) {
    final String safeMem = cert.memId
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final String suffix = safeMem.isNotEmpty ? safeMem : '${cert.ledId}';
    return 'shareholder_certificate_$suffix.$extension';
  }

  Future<void> _handleDownload() async {
    final ShareCertificateResponse? cert = _certificate;
    if (cert == null || _isDownloading) return;

    setState(() => _isDownloading = true);
    try {
      final CertificateDownloadPayload payload =
          await _resolveDownloadPayload(cert);
      final Uint8List? imageBytes = payload.firstImage;
      final Uint8List? pdfBytes = payload.pdfBytes;

      if (widget.downloadCertificateOverride != null) {
        final Uint8List? bytes = imageBytes ?? pdfBytes;
        if (bytes == null || bytes.isEmpty) {
          if (!mounted) return;
          _showSnack('Unable to download certificate');
          return;
        }
        final String ext = imageBytes != null ? 'png' : 'pdf';
        final bool saved = await widget.downloadCertificateOverride!(
          bytes,
          _certificateFileName(cert, extension: ext),
        );
        if (!mounted) return;
        _showSnack(
          saved
              ? 'Certificate downloaded to gallery'
              : 'Unable to download certificate',
        );
        return;
      }

      if (imageBytes != null && imageBytes.isNotEmpty) {
        try {
          final bool? result = await _galleryChannel.invokeMethod<bool>(
            'saveImageToGallery',
            <String, dynamic>{
              'bytes': imageBytes,
              'fileName': _certificateFileName(cert, extension: 'png'),
              'mimeType': 'image/png',
            },
          );
          if (result == true) {
            if (!mounted) return;
            _showSnack('Certificate downloaded to gallery');
            return;
          }
        } catch (_) {
          // Fall through to PDF save or Chrome download.
        }
      }

      if (pdfBytes != null && pdfBytes.isNotEmpty) {
        final bool pdfSaved = await ShareCertificateApi.savePdfToDownloads(
          bytes: pdfBytes,
          fileName: _certificateFileName(cert, extension: 'pdf'),
        );
        if (pdfSaved) {
          if (!mounted) return;
          _showSnack('Certificate saved to Downloads');
          return;
        }
      }

      // Fall back to opening the certificate URL in Chrome so the user can
      // download the PDF directly if native channels are unavailable.
      if (cert.printUrl.isNotEmpty) {
        final Future<bool> Function(String) opener =
            widget.onOpenUrlOverride ?? VersionApi.openDownloadUrl;
        final bool opened = await opener(cert.printUrl);
        if (opened) return;
      }

      if (!mounted) return;
      _showSnack('Unable to download certificate');
    } catch (_) {
      if (!mounted) return;
      _showSnack('Unable to download certificate');
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  Future<void> _handleShare() async {
    final ShareCertificateResponse? cert = _certificate;
    if (cert == null || _isSharing) return;

    setState(() => _isSharing = true);
    try {
      final CertificateDownloadPayload payload =
          await _resolveDownloadPayload(cert);
      final Uint8List? imageBytes = payload.firstImage;
      final Uint8List? pdfBytes = payload.pdfBytes;
      final Uint8List? shareBytes = imageBytes ?? pdfBytes;
      final bool sharingPdf = imageBytes == null && pdfBytes != null;

      final bool shared;
      if (widget.shareCertificateOverride != null) {
        shared = await widget.shareCertificateOverride!(shareBytes, cert);
      } else {
        final String shareText =
            'Shareholder Certificate - ${cert.name} (${cert.memId})'
            '${cert.printUrl.isNotEmpty ? '\n${cert.printUrl}' : ''}';
        shared = await ShareCertificateApi.shareCertificate(
          bytes: shareBytes,
          fileName: _certificateFileName(
            cert,
            extension: sharingPdf ? 'pdf' : 'png',
          ),
          mimeType: sharingPdf ? 'application/pdf' : 'image/png',
          text: shareText,
        );
      }
      if (!mounted) return;
      if (!shared) {
        _showSnack('Unable to share certificate');
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack('Unable to share certificate');
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: kLoginFontFamily),
        ),
        backgroundColor: kAppPrimaryColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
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
              'Certificates',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 18.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: kAppPrimaryColor),
            SizedBox(height: 12),
            Text(
              'Loading share certificate...',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4B5563),
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null || _certificate == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 42,
                color: Color(0xFF6B7280),
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage ?? 'Unable to load certificate details.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _loadCertificate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAppPrimaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Retry',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final ShareCertificateResponse cert = _certificate!;

    return RefreshIndicator(
      color: kAppPrimaryColor,
      onRefresh: _loadCertificate,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _buildShareholderDetailsCard(cert),
          const SizedBox(height: 12),
          _buildDownloadShareRow(),
        ],
      ),
    );
  }

  Widget _buildDownloadShareRow() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _isDownloading ? null : _handleDownload,
              icon: _isDownloading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kAppPrimaryColor,
                      ),
                    )
                  : const Icon(Icons.download_rounded, size: 19),
              label: Text(_isDownloading ? 'Saving...' : 'Download'),
              style: OutlinedButton.styleFrom(
                foregroundColor: kAppPrimaryColor,
                backgroundColor: Colors.white,
                side: const BorderSide(color: kAppPrimaryColor, width: 1.2),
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
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              onPressed: _isSharing ? null : _handleShare,
              icon: _isSharing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.share_rounded, size: 19),
              label: Text(_isSharing ? 'Sharing...' : 'Share'),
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
      ],
    );
  }

  Future<void> _openCertificateInChrome(ShareCertificateResponse cert) async {
    final String url = cert.printUrl.trim();
    if (url.isEmpty) {
      _showSnack('Certificate URL is unavailable');
      return;
    }
    final Future<bool> Function(String) opener =
        widget.onOpenUrlOverride ?? VersionApi.openDownloadUrl;
    final bool opened = await opener(url);
    if (!mounted) return;
    if (!opened) {
      _showSnack('Unable to open certificate URL');
    }
  }

  Widget _buildShareholderDetailsCard(ShareCertificateResponse cert) {
    final List<({String label, String value})> rows =
        <({String label, String value})>[
      (label: 'Member Name', value: cert.name.isNotEmpty ? cert.name : '-'),
      (label: 'Member ID', value: cert.memId.isNotEmpty ? cert.memId : '-'),
      (label: 'Mobile', value: cert.mobile.isNotEmpty ? cert.mobile : '-'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Shareholder Certificate',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8E5)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFEAEFED)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        rows[i].label,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF6B7280),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          rows[i].value,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => _openCertificateInChrome(cert),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('View Certificate'),
                style: TextButton.styleFrom(
                  foregroundColor: kAppPrimaryColor,
                  textStyle: const TextStyle(
                    fontFamily: kLoginFontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
