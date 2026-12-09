import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:wander_nova/core/resources/app_palette.dart';

import '../home_sections.dart' show HomeSectionHeader, homeGutter;
import 'whats_new_data.dart';

const _blue = Color(0xFF0066CB);
const _orange = AppColors.OrangeColor;

// ===========================================================================
// Seen state: unseen stories get a coloured ring, seen ones a grey ring.
// ===========================================================================

class _SeenStore {
  static const _key = 'whats_new_seen_ids';
  static final ValueNotifier<Set<String>> seen = ValueNotifier({});
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      seen.value = (prefs.getStringList(_key) ?? const []).toSet();
    } catch (_) {}
  }

  static Future<void> markSeen(String id) async {
    if (seen.value.contains(id)) return;
    seen.value = {...seen.value, id};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, seen.value.toList());
    } catch (_) {}
  }
}

// ===========================================================================
// Home rail
// ===========================================================================

/// "What's New" row of story circles on the home screen. Tapping one opens
/// [WhatsNewStoryViewer], Instagram-style.
class HomeWhatsNew extends StatefulWidget {
  const HomeWhatsNew({super.key});

  @override
  State<HomeWhatsNew> createState() => _HomeWhatsNewState();
}

class _HomeWhatsNewState extends State<HomeWhatsNew> {
  @override
  void initState() {
    super.initState();
    _SeenStore.load();
  }

  void _open(int index) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 250),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, __, ___) => WhatsNewStoryViewer(
          stories: whatsNewStories,
          initialIndex: index,
        ),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween(begin: 0.92, end: 1.0).animate(
              CurvedAnimation(parent: anim, curve: Curves.easeOut),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (whatsNewStories.isEmpty) return const SizedBox.shrink();
    final size = context.fx(84);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const HomeSectionHeader(
          title: "What's New",
          subtitle: 'Fresh features to make your trips easier',
          showViewAll: false,
        ),
        SizedBox(height: context.fx(20)),
        SizedBox(
          height: size + context.fx(52),
          child: ValueListenableBuilder<Set<String>>(
            valueListenable: _SeenStore.seen,
            builder: (context, seen, _) => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: homeGutter(context)),
              itemCount: whatsNewStories.length,
              separatorBuilder: (_, __) => SizedBox(width: context.fx(14)),
              itemBuilder: (context, i) {
                final story = whatsNewStories[i];
                return GestureDetector(
                  onTap: () => _open(i),
                  child: SizedBox(
                    width: size + context.fx(8),
                    child: Column(
                      children: [
                        _StoryRing(
                          story: story,
                          size: size,
                          seen: seen.contains(story.id),
                        ),
                        SizedBox(height: context.fx(8)),
                        Text(
                          story.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: context.ffs(12),
                            height: 1.25,
                            color: context.tFg(const Color(0xFF444444)),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Circle avatar with an Instagram-style ring: brand gradient when unseen,
/// plain grey once seen.
class _StoryRing extends StatelessWidget {
  final WhatsNewStory story;
  final double size;
  final bool seen;

  const _StoryRing({required this.story, required this.size, required this.seen});

  @override
  Widget build(BuildContext context) {
    final ring = context.fx(3);
    // Dark: the thumbnail sits in the same liquid-glass frame as the other
    // home cards (GlassFrame), with a thin brand ring outside it while the
    // story is unseen.
    if (context.isDarkMode) {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(seen ? 0 : context.fx(2)),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: seen
              ? null
              : const SweepGradient(colors: [_blue, _orange, Color(0xFFFFB36B), _blue]),
        ),
        child: GlassFrame(
          radius: 100,
          rim: 4,
          child: _StoryAvatar(story: story),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: seen
            ? null
            : const SweepGradient(colors: [_blue, _orange, Color(0xFFFFB36B), _blue]),
        color: seen ? context.tLine(const Color(0xFFD0D0D0)) : null,
      ),
      child: Container(
        padding: EdgeInsets.all(ring),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.tPage(Colors.white),
        ),
        child: _StoryAvatar(story: story),
      ),
    );
  }
}

class _StoryAvatar extends StatelessWidget {
  final WhatsNewStory story;
  final double? iconSize;

  const _StoryAvatar({required this.story, this.iconSize});

  @override
  Widget build(BuildContext context) {
    final iconFallback = LayoutBuilder(
      builder: (context, c) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: story.iconGradient,
          ),
        ),
        child: Center(
          child: Icon(
            story.icon,
            color: Colors.white,
            size: iconSize ?? c.maxWidth * 0.46,
          ),
        ),
      ),
    );
    if (story.thumbnailPadded && story.thumbnail != null) {
      // Illustration: whole image on a soft circle, like MMT's story icons.
      return LayoutBuilder(
        builder: (context, c) => Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.tBg(const Color(0xFFEAF4FF)),
          ),
          padding: EdgeInsets.all(c.maxWidth * 0.16),
          child: _AnyImage(
            src: story.thumbnail,
            fit: BoxFit.contain,
            fallback: ClipOval(child: iconFallback),
          ),
        ),
      );
    }
    return ClipOval(
      child: _AnyImage(
        src: story.thumbnail,
        fit: BoxFit.cover,
        fallback: iconFallback,
      ),
    );
  }
}

/// Shows an asset path or an http(s) URL. Shows [fallback] when [src] is
/// null, missing from the assets, or fails to download.
class _AnyImage extends StatelessWidget {
  final String? src;
  final BoxFit fit;
  final Widget fallback;

  const _AnyImage({required this.src, required this.fit, required this.fallback});

  @override
  Widget build(BuildContext context) {
    final src = this.src;
    if (src == null || src.isEmpty) return fallback;
    if (src.startsWith('http://') || src.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: src,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        placeholder: (_, __) => const SizedBox.shrink(),
        errorWidget: (_, __, ___) => fallback,
      );
    }
    return Image.asset(
      src,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

// ===========================================================================
// Full-screen story viewer
// ===========================================================================

/// Instagram-style viewer: progress bars on top, auto-advance, tap right /
/// left for next / previous, hold to pause, swipe sideways to change story,
/// swipe down to close.
class WhatsNewStoryViewer extends StatefulWidget {
  final List<WhatsNewStory> stories;
  final int initialIndex;

  const WhatsNewStoryViewer({
    super.key,
    required this.stories,
    this.initialIndex = 0,
  });

  @override
  State<WhatsNewStoryViewer> createState() => _WhatsNewStoryViewerState();
}

class _WhatsNewStoryViewerState extends State<WhatsNewStoryViewer>
    with SingleTickerProviderStateMixin {
  static const _slideDuration = Duration(seconds: 6);

  late final AnimationController _progress =
      AnimationController(vsync: this, duration: _slideDuration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _next();
        });

  late int _story = widget.initialIndex;
  int _slide = 0;
  double _dragDown = 0;

  WhatsNewStory get _current => widget.stories[_story];

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _start() {
    _SeenStore.markSeen(_current.id);
    _progress
      ..reset()
      ..forward();
  }

  void _next() {
    if (_slide < _current.slides.length - 1) {
      setState(() => _slide++);
      _start();
    } else {
      _nextStory();
    }
  }

  void _previous() {
    if (_slide > 0) {
      setState(() => _slide--);
      _start();
    } else if (_story > 0) {
      setState(() {
        _story--;
        _slide = 0;
      });
      _start();
    } else {
      _start(); // first slide of first story: just restart it
    }
  }

  void _nextStory() {
    if (_story < widget.stories.length - 1) {
      setState(() {
        _story++;
        _slide = 0;
      });
      _start();
    } else {
      _close();
    }
  }

  void _close() {
    _progress.stop();
    if (mounted) Navigator.of(context).maybePop();
  }

  void _pause() => _progress.stop();
  void _resume() {
    if (!_progress.isAnimating && _progress.value < 1) _progress.forward();
  }

  Future<void> _openCta() async {
    final builder = _current.ctaScreen;
    if (builder == null) return;
    _pause();
    await Navigator.of(context).push(MaterialPageRoute(builder: builder));
    if (mounted) _resume();
  }

  @override
  Widget build(BuildContext context) {
    final story = _current;
    final slide = story.slides[_slide];
    final hasCta = story.ctaLabel != null && story.ctaScreen != null;
    final radius = Radius.circular(context.fx(16));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Transform.translate(
        offset: Offset(0, _dragDown),
        child: Opacity(
          opacity: (1 - _dragDown / 600).clamp(0.3, 1.0),
          child: Scaffold(
            backgroundColor: Colors.black,
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) {
                        final w = MediaQuery.sizeOf(context).width;
                        d.localPosition.dx < w / 3 ? _previous() : _next();
                      },
                      onLongPressStart: (_) => _pause(),
                      onLongPressEnd: (_) => _resume(),
                      onHorizontalDragEnd: (d) {
                        final v = d.primaryVelocity ?? 0;
                        if (v < -200) {
                          _nextStory();
                        } else if (v > 200 && _story > 0) {
                          setState(() {
                            _story--;
                            _slide = 0;
                          });
                          _start();
                        }
                      },
                      onVerticalDragStart: (_) => _pause(),
                      onVerticalDragUpdate: (d) => setState(
                        () => _dragDown = (_dragDown + d.delta.dy).clamp(0, 800),
                      ),
                      onVerticalDragEnd: (d) {
                        if (_dragDown > 120 || (d.primaryVelocity ?? 0) > 700) {
                          _close();
                        } else {
                          setState(() => _dragDown = 0);
                          _resume();
                        }
                      },
                      child: ClipRRect(
                        borderRadius: hasCta
                            ? BorderRadius.vertical(bottom: radius, top: radius)
                            : BorderRadius.all(radius),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              child: _SlideBody(
                                key: ValueKey('$_story-$_slide'),
                                slide: slide,
                              ),
                            ),
                            // Dark scrim under the header for legibility.
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: context.fx(110),
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0x66000000), Color(0x00000000)],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: context.fx(10),
                              left: context.fx(12),
                              right: context.fx(12),
                              child: _ProgressBars(
                                count: story.slides.length,
                                index: _slide,
                                progress: _progress,
                              ),
                            ),
                            Positioned(
                              top: context.fx(26),
                              left: context.fx(12),
                              right: context.fx(4),
                              child: Row(
                                children: [
                                  Container(
                                    width: context.fx(40),
                                    height: context.fx(40),
                                    padding: EdgeInsets.all(context.fx(2)),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white,
                                    ),
                                    child: _StoryAvatar(
                                      story: story,
                                      iconSize: context.fx(18),
                                    ),
                                  ),
                                  SizedBox(width: context.fx(10)),
                                  Expanded(
                                    child: Text(
                                      story.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: context.ffs(16),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _close,
                                    icon: Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: context.fx(28),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (hasCta)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        context.fx(16),
                        context.fx(14),
                        context.fx(16),
                        context.fx(10),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: context.fx(52),
                        child: ElevatedButton(
                          onPressed: _openCta,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3A3A3C),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(context.fx(10)),
                            ),
                          ),
                          child: Text(
                            story.ctaLabel!,
                            style: TextStyle(
                              fontSize: context.ffs(17),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressBars extends StatelessWidget {
  final int count;
  final int index;
  final Animation<double> progress;

  const _ProgressBars({
    required this.count,
    required this.index,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) => Row(
        children: [
          for (int i = 0; i < count; i++) ...[
            if (i > 0) SizedBox(width: context.fx(4)),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  minHeight: context.fx(3),
                  value: i < index ? 1 : (i == index ? progress.value : 0),
                  backgroundColor: Colors.white.withValues(alpha: 0.35),
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One drawn page: optional background picture, tag ribbon, title,
/// subtitle, 2×2 points and a hero picture (or icon) at the bottom.
class _SlideBody extends StatelessWidget {
  final WhatsNewSlide slide;

  const _SlideBody({super.key, required this.slide});

  @override
  Widget build(BuildContext context) {
    final dark = slide.background.first.computeLuminance() < 0.3;
    final ink = dark ? Colors.white : const Color(0xFF1C1C1E);
    final soft = dark ? Colors.white70 : const Color(0xFF3C3C43);
    final iconBg = dark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFF14427A);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: slide.background,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (slide.backgroundImage != null)
            _AnyImage(
              src: slide.backgroundImage,
              fit: BoxFit.cover,
              fallback: const SizedBox.shrink(),
            ),
          LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    context.fx(20),
                    context.fx(110),
                    context.fx(20),
                    context.fx(28),
                  ),
                  child: Column(
                    children: [
                      _Ribbon(text: slide.tag),
                      SizedBox(height: context.fx(12)),
                      Text(
                        slide.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.ffs(28),
                          fontWeight: FontWeight.w800,
                          color: ink,
                          height: 1.15,
                        ),
                      ),
                      if (slide.subtitle.isNotEmpty) ...[
                        SizedBox(height: context.fx(8)),
                        Text(
                          slide.subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: context.ffs(16),
                            color: soft,
                            height: 1.35,
                          ),
                        ),
                      ],
                      SizedBox(height: context.fx(14)),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _dash(context, _blue),
                          SizedBox(width: context.fx(4)),
                          _dash(context, _orange),
                        ],
                      ),
                      if (slide.points.isNotEmpty) ...[
                        SizedBox(height: context.fx(28)),
                        Wrap(
                          runSpacing: context.fx(24),
                          children: [
                            for (final p in slide.points)
                              FractionallySizedBox(
                                widthFactor: 0.5,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: context.fx(6)),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: context.fx(54),
                                        height: context.fx(54),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: iconBg,
                                        ),
                                        child: Icon(p.icon,
                                            color: Colors.white,
                                            size: context.fx(26)),
                                      ),
                                      SizedBox(height: context.fx(10)),
                                      Text(
                                        p.title,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: context.ffs(15),
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                      ),
                                      SizedBox(height: context.fx(4)),
                                      Text(
                                        p.text,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: context.ffs(12.5),
                                          color: soft,
                                          // height: 1.3,
                                          height: context.h(1.3),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      SizedBox(height: context.fx(32)),
                      _Hero(slide: slide, dark: dark),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dash(BuildContext context, Color c) => Container(
        width: context.fx(26),
        height: context.fx(4),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
      );
}

/// Orange "INTRODUCING" ribbon with notched ends.
class _Ribbon extends StatelessWidget {
  final String text;

  const _Ribbon({required this.text});

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _RibbonClipper(),
      child: Container(
        color: const Color(0xFFE8431A),
        padding: EdgeInsets.symmetric(
          horizontal: context.fx(26),
          vertical: context.fx(5),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: Colors.white,
            fontSize: context.ffs(13),
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

class _RibbonClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    final n = s.height * 0.45;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width - n, s.height / 2)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..lineTo(n, s.height / 2)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Picture at the bottom of a slide; the glowing icon if there is none.
class _Hero extends StatelessWidget {
  final WhatsNewSlide slide;
  final bool dark;

  const _Hero({required this.slide, required this.dark});

  @override
  Widget build(BuildContext context) {
    final size = context.fx(150);
    final iconHero = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            (dark ? Colors.white : _blue).withValues(alpha: 0.28),
            (dark ? Colors.white : _blue).withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Center(
        child: Container(
          width: size * 0.62,
          height: size * 0.62,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF5FD0FF), _blue],
            ),
            boxShadow: [
              BoxShadow(
                color: _blue.withValues(alpha: 0.45),
                blurRadius: 30,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Icon(slide.heroIcon, color: Colors.white, size: size * 0.32),
        ),
      ),
    );
    if (slide.heroImage == null) return iconHero;

    return ClipRRect(
      borderRadius: BorderRadius.circular(context.fx(16)),
      child: SizedBox(
        width: double.infinity,
        height: context.fx(220),
        child: _AnyImage(
          src: slide.heroImage,
          fit: BoxFit.contain,
          fallback: Center(child: iconHero),
        ),
      ),
    );
  }
}
