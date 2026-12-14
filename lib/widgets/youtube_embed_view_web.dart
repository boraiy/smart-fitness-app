import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// Web implementation rendering a responsive YouTube embed iframe inline.
class YouTubeEmbedView extends StatelessWidget {
  final String videoId;

  const YouTubeEmbedView({super.key, required this.videoId});

  @override
  Widget build(BuildContext context) {
    final embedUrl =
        'https://www.youtube.com/embed/$videoId'
        '?autoplay=1&rel=0&modestbranding=1&playsinline=1';

    return ColoredBox(
      color: Colors.black,
      child: HtmlElementView.fromTagName(
        key: ValueKey('yt_iframe_$videoId'),
        tagName: 'iframe',
        onElementCreated: (Object element) {
          final iframe = element as web.HTMLIFrameElement;
          iframe.src = embedUrl;
          iframe.style.border = 'none';
          iframe.style.width = '100%';
          iframe.style.height = '100%';
          iframe.allowFullscreen = true;
          iframe.allow =
              'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share';
        },
      ),
    );
  }
}
