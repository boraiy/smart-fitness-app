import 'package:flutter/material.dart';

/// Fallback embed placeholder when running on unsupported test/headless targets.
class YouTubeEmbedView extends StatelessWidget {
  final String videoId;

  const YouTubeEmbedView({super.key, required this.videoId});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Text(
        'YouTube: $videoId',
        style: const TextStyle(color: Colors.white70, fontSize: 13),
      ),
    );
  }
}
