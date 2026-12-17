import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/scheme_api.dart';
import 'package:society_customer_app/login/login.dart';

const Color kSchemeTabSelectedColor = Color(0xFFDEC371);
const Color kSchemePageBgColor = Color(0xFFF6F7F8);

/// Displays FD and RD society schemes fetched from [SchemeApi].
class SocietySchemesScreen extends StatefulWidget {
  const SocietySchemesScreen({super.key, this.schemeApi});

  final SchemeApi? schemeApi;

  @override
  State<SocietySchemesScreen> createState() => _SocietySchemesScreenState();
}

class _SocietySchemesScreenState extends State<SocietySchemesScreen> {
  late final SchemeApi _schemeApi;
  int _selectedSchemeType = 1; // 1 = FD, 2 = RD
  bool _isLoading = true;
  String? _errorMessage;
  List<SchemeModel> _allSchemes = const <SchemeModel>[];

  @override
  void initState() {
    super.initState();
    _schemeApi = widget.schemeApi ?? SchemeApi();
    _loadSchemes();
  }

  Future<void> _loadSchemes() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final List<SchemeModel> schemes = await _schemeApi.fetchSchemes();
      if (!mounted) return;
      setState(() {
        _allSchemes = schemes;
        _isLoading = false;
      });
    } on SchemeApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load schemes. Please try again.';
        _isLoading = false;
      });
    }
  }

  List<SchemeModel> get _filteredSchemes {
    final String expectedCode = _selectedSchemeType == 1 ? 'FD' : 'RD';
    return _allSchemes.where((SchemeModel scheme) {
      if (scheme.schemeType != 0) {
        return scheme.schemeType == _selectedSchemeType;
      }
      return scheme.schemeTypeName.toUpperCase() == expectedCode;
    }).toList();
  }

  void _openFullScreenImage(SchemeModel scheme) {
    if (scheme.schemeImg.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => _SchemeImageViewerPage(
          scheme: scheme,
        ),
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
          backgroundColor: kSchemePageBgColor,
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
              'Schemes',
              style: TextStyle(
                fontFamily: kLoginFontFamily,
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          body: Column(
            children: [
              _buildFilterTabs(),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTabs() {
    return Container(
      color: kSchemePageBgColor,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: _SchemeTabButton(
              label: 'FD (Fixed Deposit)',
              isSelected: _selectedSchemeType == 1,
              onTap: () => setState(() => _selectedSchemeType = 1),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _SchemeTabButton(
              label: 'RD (Recurring Deposit)',
              isSelected: _selectedSchemeType == 2,
              onTap: () => setState(() => _selectedSchemeType = 2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kAppPrimaryColor),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 46,
                color: Color(0xFF9CA3AF),
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadSchemes,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAppPrimaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final List<SchemeModel> schemes = _filteredSchemes;
    if (schemes.isEmpty) {
      return RefreshIndicator(
        color: kAppPrimaryColor,
        onRefresh: _loadSchemes,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Center(
              child: Text(
                'No schemes available',
                style: TextStyle(
                  fontSize: 15,
                  color: Color(0xFF6B7280),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: kAppPrimaryColor,
      onRefresh: _loadSchemes,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        itemCount: schemes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (BuildContext context, int index) {
          final SchemeModel scheme = schemes[index];
          return _SchemeCard(
            scheme: scheme,
            onTapImage: () => _openFullScreenImage(scheme),
          );
        },
      ),
    );
  }
}

class _SchemeTabButton extends StatelessWidget {
  const _SchemeTabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? kSchemeTabSelectedColor : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: kSchemeTabSelectedColor,
              width: 1.2,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? Colors.white : const Color(0xFF1F2937),
            ),
          ),
        ),
      ),
    );
  }
}

class _SchemeCard extends StatelessWidget {
  const _SchemeCard({
    required this.scheme,
    required this.onTapImage,
  });

  final SchemeModel scheme;
  final VoidCallback onTapImage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE9ECEF)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            scheme.name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF111827),
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: onTapImage,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 165,
                    child: Transform.scale(
                      scale: 1.12,
                      alignment: const Alignment(0, -0.25),
                      child: Image.network(
                        scheme.schemeImg,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.25),
                        loadingBuilder: (
                          BuildContext context,
                          Widget child,
                          ImageChunkEvent? loadingProgress,
                        ) {
                          if (loadingProgress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: kAppPrimaryColor,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 165,
                            color: const Color(0xFFF8FAFC),
                            alignment: Alignment.center,
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.image_not_supported_outlined,
                                  color: Color(0xFF9CA3AF),
                                  size: 30,
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Preview unavailable',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF6B7280),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.search_rounded,
                            size: 12.5,
                            color: Colors.white,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Tap to view',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SchemeImageViewerPage extends StatelessWidget {
  const _SchemeImageViewerPage({required this.scheme});

  final SchemeModel scheme;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: kAppPrimaryColor,
        foregroundColor: Colors.white,
        title: Text(
          scheme.name,
          style: const TextStyle(
            fontFamily: kLoginFontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: InteractiveViewer(
        minScale: 0.8,
        maxScale: 4.5,
        child: Center(
          child: Image.network(
            scheme.schemeImg,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return const Center(
                child: Text(
                  'Failed to load scheme image',
                  style: TextStyle(color: Colors.white70),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
