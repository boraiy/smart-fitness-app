import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Mobile implementation loading the YouTube embed inside an in-app WebView.
class YouTubeEmbedView extends StatefulWidget {
  final String videoId;

  const YouTubeEmbedView({super.key, required this.videoId});

  @override
  State<YouTubeEmbedView> createState() => _YouTubeEmbedViewState();
}

class _YouTubeEmbedViewState extends State<YouTubeEmbedView> {
  late final WebViewController _controller;

  String _embedUrl(String videoId) =>
      'https://www.youtube.com/embed/$videoId'
      '?autoplay=1&rel=0&modestbranding=1&playsinline=1';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF000000))
      ..loadRequest(Uri.parse(_embedUrl(widget.videoId)));
  }

  @override
  void didUpdateWidget(covariant YouTubeEmbedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _controller.loadRequest(Uri.parse(_embedUrl(widget.videoId)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: WebViewWidget(controller: _controller),
    );
  }
}
