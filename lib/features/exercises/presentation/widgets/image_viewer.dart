import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

/// Full-screen exercise pictures: swipe between the start and finish frames,
/// pinch (or double-tap) to zoom. Opens from the exercise page and from the
/// thumbnail in a workout.
Future<void> showExerciseImages(
  BuildContext context, {
  required List<String> assets,
  required String title,
  int initial = 0,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          _ImageViewer(assets: assets, title: title, initial: initial),
    ),
  );
}

class _ImageViewer extends StatefulWidget {
  const _ImageViewer({
    required this.assets,
    required this.title,
    required this.initial,
  });

  final List<String> assets;
  final String title;
  final int initial;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labels = widget.assets.length == 2 ? const ['Start', 'Finish'] : null;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (p) => setState(() => _page = p),
              children: [
                for (final a in widget.assets) _ZoomableImage(asset: a),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.assets.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s),
                      child: ChoiceChip(
                        label: Text(labels?[i] ?? '${i + 1}'),
                        selected: i == _page,
                        onSelected: (_) => _pages.animateToPage(
                          i,
                          duration: Motion.medium,
                          curve: Curves.easeOut,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: Space.l),
            child: Text(
              'Pinch or double-tap to zoom · swipe for the other '
              'frame',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomableImage extends StatefulWidget {
  const _ZoomableImage({required this.asset});
  final String asset;

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage> {
  final _controller = TransformationController();
  TapDownDetails? _tap;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _tap = d,
      onDoubleTap: () {
        if (_controller.value != Matrix4.identity()) {
          _controller.value = Matrix4.identity();
        } else if (_tap != null) {
          final p = _tap!.localPosition;
          _controller.value = Matrix4.identity()
            ..translateByDouble(-p.dx, -p.dy, 0, 1)
            ..scaleByDouble(2.0, 2.0, 1, 1);
        }
      },
      child: InteractiveViewer(
        transformationController: _controller,
        minScale: 1,
        maxScale: 4,
        child: Center(child: Image.asset(widget.asset, fit: BoxFit.contain)),
      ),
    );
  }
}
