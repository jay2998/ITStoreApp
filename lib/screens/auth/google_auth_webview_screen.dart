import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/api/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/app_snackbar.dart';

/// In-app Google OAuth Login Webview Screen
/// Intercepts the backend redirection to /auth/google/callback?code=...
/// and exchanges the one-time code for user session & JWT token.
class GoogleAuthWebViewScreen extends StatefulWidget {
  const GoogleAuthWebViewScreen({super.key});

  @override
  State<GoogleAuthWebViewScreen> createState() =>
      _GoogleAuthWebViewScreenState();
}

class _GoogleAuthWebViewScreenState extends State<GoogleAuthWebViewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  void _initWebView() {
    final startUrl = '${ApiEndpoints.baseUrl}/auth/google';

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            _checkOAuthCallback(url);
          },
          onPageFinished: (String url) {
            if (mounted) {
              setState(() => _isLoading = false);
            }
            _checkOAuthCallback(url);
          },
          onNavigationRequest: (NavigationRequest request) {
            if (_checkOAuthCallback(request.url)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onWebResourceError: (WebResourceError error) {
            // Ignore subframe or cancellation errors
            if (error.errorCode != -999) {
              debugPrint('WebView error: ${error.description}');
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(startUrl));
  }

  bool _checkOAuthCallback(String urlString) {
    final uri = Uri.tryParse(urlString);
    if (uri == null) return false;

    final expectedHost = Uri.parse(ApiEndpoints.baseUrl).host;
    if (uri.host != expectedHost &&
        !uri.host.endsWith('itstore.alrehmaneyehospital.com') &&
        !uri.host.contains('accounts.google.com')) {
      return false;
    }

    // Intercept redirect to callback
    if (uri.path.contains('/auth/google/callback')) {
      final code = uri.queryParameters['code'];
      final error = uri.queryParameters['error'];

      if (error != null && error.isNotEmpty) {
        if (mounted) {
          setState(() {
            _errorMessage = error;
            _isLoading = false;
          });
        }
        return true;
      }

      if (code != null && code.isNotEmpty) {
        _handleExchangeCode(code);
        return true;
      }
    }
    return false;
  }

  void _handleExchangeCode(String code) async {
    if (mounted) {
      setState(() => _isLoading = true);
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.exchangeGoogleCode(code);

    if (!mounted) return;

    if (success) {
      // Shared helper so this confirmation matches the rest of the app.
      AppSnackbar.success(context, 'Successfully signed in with Google!');
      Navigator.pop(context, true);
    } else {
      setState(() {
        _errorMessage = auth.errorMessage ?? 'Google authentication failed.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.onPrimary,
      appBar: AppBar(
        backgroundColor: AppColors.onPrimary,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Google Sign-In',
          style: AppTypography.headingMedium.copyWith(fontSize: 17),
        ),
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(
            Icons.close_rounded,
            size: 22,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.8),
          child: Container(color: AppColors.border, height: 0.8),
        ),
      ),
      body: Stack(
        children: [
          if (_errorMessage == null)
            WebViewWidget(controller: _controller)
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.primary,
                      size: 48,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Google Sign-In Failed',
                      style: AppTypography.headingMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _errorMessage = null;
                          _isLoading = true;
                        });
                        _controller.loadRequest(
                          Uri.parse('${ApiEndpoints.baseUrl}/auth/google'),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            ),

          if (_isLoading)
            Container(
              color: AppColors.onPrimary.withValues(alpha: 0.85),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Connecting to Google...',
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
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
