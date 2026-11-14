import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/intro_providers.dart';

class _Slide {
  const _Slide(this.title, this.subtitle, this.image);

  final String title;
  final String subtitle;
  final String image;
}

const _slides = [
  _Slide('Want to play sports but don’t have anyone to play with?', '', 'assets/images/intro/slide1.png'),
  _Slide(
    'Find people to play with!',
    'Match with players by sport, level, and availability.',
    'assets/images/intro/slide2.png',
  ),
  _Slide(
    'Play games without the CHAOS',
    'Host or join games, discover courts, and manage everything in one place.',
    'assets/images/intro/slide3.png',
  ),
  _Slide(
    'Play together.\nStay active. Have fun.',
    'Share moments, join the community,\nand keep showing up!',
    'assets/images/intro/slide4.png',
  ),
];

const _green = Color(0xFF22C55E);

/// Four full-screen pictures with a line each, before the first sign-in. Swipe or press Next; the last one says
/// Get Started and leaves for good.
class IntroPage extends ConsumerStatefulWidget {
  const IntroPage({super.key});

  @override
  ConsumerState<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends ConsumerState<IntroPage> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _last => _page == _slides.length - 1;

  void _next() {
    if (_last) {
      ref.read(introSeenProvider.notifier).markSeen();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery(
        // Text lies over a picture here, so it keeps its design size when text is enlarged.
        data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                key: const Key('intro-pages'),
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
              ),
              Positioned(
                left: 22,
                right: 22,
                bottom: math.max(media.padding.bottom, 12) + 22,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          label: 'Screen ${_page + 1} of ${_slides.length}',
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < _slides.length; i++)
                                AnimatedContainer(
                                  key: Key('intro-dot-$i'),
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  width: i == _page ? 22 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: i == _page
                                        ? _green.withValues(alpha: 0.95)
                                        : Colors.white.withValues(alpha: 0.35),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _Button(label: _last ? 'Get Started' : 'Next', onTap: _next),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          slide.image,
          fit: BoxFit.cover,
          cacheWidth: 1200,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF001F3E)),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x33000000), Color(0x66000000), Color(0xB3000000)],
              stops: [0, 0.55, 1],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(22, math.max(top, 40) + 28 + 60, 22, 0),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      slide.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        shadows: [Shadow(color: Color(0x73000000), blurRadius: 30, offset: Offset(0, 8))],
                      ),
                    ),
                  ),
                  if (slide.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      slide.subtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 16,
                        height: 1.35,
                        shadows: const [Shadow(color: Color(0x59000000), blurRadius: 22, offset: Offset(0, 8))],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      gradient: LinearGradient(
        colors: [Colors.white.withValues(alpha: 0.08), _green.withValues(alpha: 0.45), _green.withValues(alpha: 0.92)],
        stops: const [0, 0.4, 1],
      ),
      boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 40, offset: Offset(0, 18))],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: const Key('intro-next'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 52,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    ),
  );
}
