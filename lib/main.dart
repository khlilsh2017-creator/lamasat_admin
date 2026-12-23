import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0xFF104080),
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const LamasatAdminApp());
}

class LamasatAdminApp extends StatelessWidget {
  const LamasatAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'إدارة لمسات',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'YE'),
      supportedLocales: const [Locale('ar', 'YE'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF104080),
          primary: const Color(0xFF104080),
          secondary: const Color(0xFFF08010),
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
      ),
      home: const AdminWebShell(),
    );
  }
}

class AdminWebShell extends StatefulWidget {
  const AdminWebShell({super.key});

  @override
  State<AdminWebShell> createState() => _AdminWebShellState();
}

class _AdminWebShellState extends State<AdminWebShell> {
  static const String _baseUrl = 'https://ibnalmukhtar.com';
  // فتح مباشر على شاشة الإدارة (الطلبات) بدلاً من شاشة الدخول المتكررة
  static const String _homeUrl = '$_baseUrl/orders.html';

  late final WebViewController _controller;
  late final Widget _webView;
  final ValueNotifier<int> _progress = ValueNotifier<int>(0);
  final ValueNotifier<bool> _hasError = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  @override
  void dispose() {
    _progress.dispose();
    _hasError.dispose();
    super.dispose();
  }

  void _initWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFF4F6FA))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            _progress.value = p;
          },
          onPageStarted: (_) {
            _hasError.value = false;
            _progress.value = 10;
          },
          onPageFinished: (_) {
            _progress.value = 100;
            // فك أي قفل للتمرير العمودي ناتج عن overflow-x: hidden على html/body
            _controller.runJavaScript(
              "document.documentElement.style.overflowX='clip';"
              "document.documentElement.style.overflowY='auto';"
              "document.body.style.overflowX='clip';"
              "document.body.style.overflowY='auto';"
              "document.body.style.touchAction='pan-y';",
            );
          },
          onWebResourceError: (err) {
            if (err.isForMainFrame == true) {
              _progress.value = 100;
              _hasError.value = true;
            }
          },
          onNavigationRequest: (request) {
            final url = request.url;
            if (url.startsWith('https://wa.me') ||
                url.startsWith('whatsapp:') ||
                url.startsWith('tel:') ||
                url.startsWith('mailto:')) {
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(_homeUrl));

    if (!kIsWeb && _controller.platform is AndroidWebViewController) {
      final androidCtrl = _controller.platform as AndroidWebViewController;
      androidCtrl.setOnShowFileSelector(_androidFilePicker);
      androidCtrl.setMediaPlaybackRequiresUserGesture(false);

      // تفعيل Hybrid Composition لأداء سلس 60fps ومنع تجمّد اللمس والتمرير على أندرويد
      _webView = WebViewWidget.fromPlatformCreationParams(
        params: AndroidWebViewWidgetCreationParams(
          controller: androidCtrl,
          displayWithHybridComposition: true,
        ),
      );
    } else {
      _webView = WebViewWidget(controller: _controller);
    }
  }

  Future<List<String>> _androidFilePicker(FileSelectorParams params) async {
    try {
      final allowMultiple = params.mode == FileSelectorMode.openMultiple;
      final wantsImage = params.acceptTypes.any(
        (t) => t.toLowerCase().contains('image'),
      );
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: allowMultiple,
        type: wantsImage ? FileType.image : FileType.any,
      );
      if (result == null) return [];
      return result.files
          .where((f) => f.path != null && f.path!.isNotEmpty)
          .map((f) => Uri.file(f.path!).toString())
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _handleBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return;
    }
    if (!mounted) return;
    final exitApp = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'الخروج من تطبيق الإدارة',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: const Text('هل تريد الخروج من لوحة إدارة لمسات منزلية؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('البقاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF08010),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (exitApp == true) {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              // WebView ثابت لا يُعاد بناؤه أبداً أثناء التحميل لمنع التجمّد
              _webView,
              ValueListenableBuilder<int>(
                valueListenable: _progress,
                builder: (_, p, __) {
                  if (p <= 0 || p >= 100) return const SizedBox.shrink();
                  return Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      value: p / 100.0,
                      minHeight: 3,
                      color: const Color(0xFFF08010),
                      backgroundColor:
                          const Color(0xFF104080).withOpacity(0.15),
                    ),
                  );
                },
              ),
              ValueListenableBuilder<bool>(
                valueListenable: _hasError,
                builder: (_, err, __) {
                  if (!err) return const SizedBox.shrink();
                  return Container(
                    color: const Color(0xFFF4F6FA),
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset('assets/logo.png', width: 76, height: 76),
                          const SizedBox(height: 16),
                          const Text(
                            'تعذر الاتصال بلوحة الإدارة',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF104080),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'تحقق من اتصال الإنترنت ثم اضغط إعادة المحاولة',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF08010),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                            onPressed: () {
                              _hasError.value = false;
                              _progress.value = 10;
                              _controller.reload();
                            },
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
