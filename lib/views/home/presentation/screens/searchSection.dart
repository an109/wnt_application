import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:flutter/services.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../../common_widgets/voice_listening_overlay.dart';
import '../../../TrishaAI/presentation/screen/trisha_chat_screen.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
class SlidingSearchSection extends StatefulWidget {
  final bool isVisible;
  final VoidCallback? onHide;
  final String? initialSearchText;

  const SlidingSearchSection({
    super.key,
    required this.isVisible,
    this.onHide,
    this.initialSearchText,
    this.startWithVoice = false,
  });

  final bool startWithVoice;

  @override
  State<SlidingSearchSection> createState() => _SlidingSearchSectionState();
}

class _SlidingSearchSectionState extends State<SlidingSearchSection>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;
  bool _isListening = false;
  String _recognizedText = '';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    if (widget.isVisible) {
      _controller.forward();
      // Focus the search field after animation completes
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed && !_isListening) {
          _searchFocusNode.requestFocus();
        }
      });
    }

    if (widget.initialSearchText != null) {
      _searchController.text = widget.initialSearchText!;
    }

    if (widget.isVisible && widget.startWithVoice) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _toggleListening());
    }
  }

  @override
  void didUpdateWidget(SlidingSearchSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      if (widget.startWithVoice) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _toggleListening());
      }
      _controller.forward();
      // Focus the search field after animation completes
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed && !_isListening) {
          _searchFocusNode.requestFocus();
        }
      });
    } else if (!widget.isVisible && oldWidget.isVisible) {
      if (_isListening) {
        _speech.stop();
        _isListening = false;
      }
      _searchFocusNode.unfocus();
      _controller.reverse();
    }
  }

  void _goToTrisha(String prompt) {
    widget.onHide?.call();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TrishaChatScreen(initialPrompt: prompt)),
    );
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    bool available = _speechReady;
    if (!available) {
      try {
        available = await _speech.initialize(
          onStatus: (status) {
            if ((status == 'done' || status == 'notListening') && mounted) {
              setState(() => _isListening = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _isListening = false);
          },
        );
      } catch (_) {
        available = false;
      }
    }
    _speechReady = available;

    if (!mounted) return;
    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voice search is unavailable. Please allow microphone access.'),
        ),
      );
      return;
    }

    _searchFocusNode.unfocus();
    setState(() {
      _isListening = true;
      _recognizedText = '';
    });
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(partialResults: true),
      onResult: (result) {
        if (!mounted) return;
        setState(() => _recognizedText = result.recognizedWords);
        _searchController.value = TextEditingValue(
          text: result.recognizedWords,
          selection: TextSelection.collapsed(offset: result.recognizedWords.length),
        );
      },
    );
  }

  @override
  void dispose() {
    _speech.cancel();
    _searchFocusNode.dispose();
    _searchController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (_controller.isDismissed) {
          return const SizedBox.shrink();
        }

        return SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(opacity: _fadeAnimation, child: child),
        );
      },
      child: _buildSearchSection(context),
    );
  }

  Widget _buildSearchSection(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        GestureDetector(
          onTap: () {
            widget.onHide?.call();
          },
          behavior: HitTestBehavior.translucent,
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: Colors.black.withOpacity(0.5),
            child: Column(
              children: [
                Container(
              width: double.infinity,
              margin: EdgeInsets.zero,
              padding: EdgeInsets.fromLTRB(
                context.w(16),
                topInset + context.h(16),
                context.w(16),
                context.h(16),
              ),

              decoration: BoxDecoration(
                color: context.isDarkMode ? Colors.black : null,
                gradient: context.isDarkMode
                    ? null
                    : const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFE3EFFF), Colors.white],
                      ),
                // borderRadius: BorderRadius.zero,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(context.r(24)),
                  bottomRight: Radius.circular(context.r(24)),
                ),
              ),
              child: GestureDetector(
                onTap: () {}, // Prevent closing when tapping inside
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Expanded Search Bar - matches hero style exactly
                    _darkGlass(
                      radius: context.r(50),
                      child: Container(
                      height: context.isDarkMode ? context.h(52) : context.h(44),
                      padding: EdgeInsets.symmetric(horizontal: context.w(16)),
                      decoration: BoxDecoration(
                        color: context.isDarkMode ? null : Colors.white,
                        borderRadius: BorderRadius.circular(context.r(50)),
                      ),
                      child: Row(
                        children: [
                          ClipOval(
                            child: Image.asset(
                              'assets/Newgif/search.gif',
                              width: context.w(18),
                              height: context.w(18),
                              fit: BoxFit.contain,
                            ),
                          ),
                          SizedBox(width: context.w(12)),
                          Expanded(
                            child: TextField(
                              focusNode: _searchFocusNode,
                              controller: _searchController,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: 'Search places',
                                hintStyle: TextStyle(
                                  color: context.isDarkMode
                                      ? const Color(0xFF8E8E93)
                                      : Colors.grey,
                                  fontSize: context.fs(14),
                                  fontWeight: FontWeight.w400,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                              style: TextStyle(
                                fontSize: context.fs(14),
                                fontWeight: FontWeight.w400,
                                color: context.isDarkMode ? Colors.white : null,
                              ),
                              // onSubmitted: (value) {
                              //   // Handle search submission
                              //   widget.onHide?.call();
                              // },
                              onSubmitted: (value) {
                                final text = value.trim();
                                if (text.isEmpty) return;
                                _goToTrisha(text);
                              },
                            ),

                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _toggleListening,
                            child: Padding(
                              padding: EdgeInsets.all(context.w(6)),
                              child: context.isDarkMode
                                  ? Icon(
                                      Icons.mic_rounded,
                                      size: context.w(22),
                                      color: const Color(0xFF3A9BE0),
                                    )
                                  : Image.asset(
                                      'assets/NewIcons/aimic.png',
                                      width: context.w(14),
                                      height: context.w(14),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    )),

                    SizedBox(height: context.h(30)),

                    // Show listening animation OR trending prompts
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: _isListening
                          ? _buildListeningSection(context)
                          : _buildTrendingPromptsSection(context),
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
    );
  }

  /// Dark mode: a dark pane with the lit glass rim (light mode: [child]).
  Widget _darkGlass({required double radius, required Widget child, Key? key}) {
    if (!context.isDarkMode) return child;
    return LiquidGlass(
      key: key,
      borderRadius: BorderRadius.circular(radius),
      color: const Color(0xFF1A1A1C),
      tint: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x0FFFFFFF), Color(0x00FFFFFF)],
      ),
      intensity: 0.8,
      child: child,
    );
  }

  Widget _buildTrendingPromptsSection(BuildContext context) {
    final dark = context.isDarkMode;
    return _darkGlass(
      key: const ValueKey('trending'),
      radius: context.r(24),
      child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(16),
        vertical: dark ? context.h(18) : context.h(12),
      ),
      decoration: dark ? null : BoxDecoration(
        borderRadius: BorderRadius.circular(context.r(24)),
        color: context.tBg(Colors.white),
        border: Border.all(
          color: context.tLine(Colors.grey.shade200),
          width: 0.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: context.h(12),
            offset: Offset(0, -context.h(19)),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TRENDING PROMPTS',
            style: TextStyle(
              fontSize: context.fs(10),
              fontWeight: dark ? FontWeight.w500 : FontWeight.w600,
              color: dark ? const Color(0xFF8E8E93) : AppColors.grey,
              letterSpacing: 1.0,
            ),
          ),
          SizedBox(height: context.h(20)),
          _buildTrendingItem(
            icon: 'assets/NewIcons/prompt1.png',
            categoryIcon: Icons.flight,
            fallbackIcon: Icons.flight,
            category: 'FLIGHTS',
            categoryColor: AppColors.AppBlue,
            title: 'Cheapest flights to Goa',
            onTap: () => _goToTrisha('Cheapest flights to Goa'),
          ),
          SizedBox(height: context.h(20)),
          _buildTrendingItem(
            icon: 'assets/NewIcons/prompt2.png',
            categoryIcon: dark ? Icons.event_note_outlined : Icons.account_balance_sharp,
            fallbackIcon: Icons.travel_explore,
            category: 'TRIP PLANNING',
            outlined: true,
            categoryColor: AppColors.AppBlue,
            title: 'Plan an itinerary covering Goa in 5 days',
            onTap: () => _goToTrisha('Plan an itinerary covering Goa in 5 days'),
          ),
          SizedBox(height: context.h(20)),
          _buildTrendingItem(
            icon: 'assets/NewIcons/prompt3.png',
            categoryIcon: dark ? Icons.bed_outlined : Icons.hotel_outlined,
            fallbackIcon: Icons.hotel,
            category: 'HOTELS',
            categoryColor: AppColors.AppBlue,
            title: 'Recommend some iconic palace hotels to stay in Udaipur',
            onTap: () => _goToTrisha('Recommend some iconic palace hotels to stay in Udaipur'),
          ),
          if (dark) SizedBox(height: context.h(8)),
        ],
      ),
    ));
  }

  Widget _buildListeningSection(BuildContext context) {
    return _darkGlass(
      key: const ValueKey('listening'),
      radius: context.r(24),
      child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(16),
        vertical: context.h(24),
      ),
      decoration: context.isDarkMode ? null : BoxDecoration(
        borderRadius: BorderRadius.circular(context.r(24)),
        color: Colors.white,
        border: Border.all(
          color: Colors.grey.shade200,
          width: 0.1,
        ),
      ),
      child: VoiceListeningOverlay(
        recognizedText: _recognizedText,
        onCancel: _toggleListening,
        embedded: true,
      ),
    ));
  }

  Widget _buildTrendingItem({
    required String icon,
    required IconData categoryIcon,
    required IconData fallbackIcon,
    required String category,
    required Color categoryColor,
    required String title,
    required VoidCallback? onTap,
    bool outlined = false,
  }) {
    final dark = context.isDarkMode;
    const darkBlue = Color(0xFF3A9BE0);
    return GestureDetector(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: context.w(44),
            height: context.w(44),
            // decoration: BoxDecoration(
            //   color: Colors.white,
            //   borderRadius: BorderRadius.circular(12),
            //   boxShadow: [
            //     BoxShadow(
            //       color: Colors.black.withOpacity(0.25),
            //       blurRadius: 8,
            //       offset: const Offset(0, 2),
            //     ),
            //   ],
            // ),
            child: Center(
              child: Image.asset(
                icon,
                width: context.w(28),
                height: context.w(28),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Icon(fallbackIcon, color: categoryColor, size: context.w(24));
                },
              ),
            ),
          ),
          SizedBox(width: context.w(16)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Text(
                //   category,
                //   style: TextStyle(
                //     fontSize: 10,
                //     fontWeight: FontWeight.w700,
                //     color: categoryColor,
                //     letterSpacing: 0.5,
                //   ),
                // ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(8),
                    vertical: dark ? context.h(4) : context.h(2),
                  ),
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF2A2A2D)
                        : const Color(0xFF00A1E4).withOpacity(0.04),
                    border: dark && outlined
                        ? Border.all(color: const Color(0xD9FFFFFF), width: 1)
                        : null,
                    borderRadius: BorderRadius.circular(context.r(12)),
                    // border: Border.all(
                    //   color: AppColors.AppBlue.withOpacity(0.15),
                    // ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        categoryIcon,
                        size: context.w(14),
                        color: dark ? darkBlue : AppColors.AppBlue,
                      ),
                      SizedBox(width: context.w(5)),
                      Text(
                        category,
                        style: TextStyle(
                          fontSize: context.fs(10),
                          fontWeight: FontWeight.w700,
                          color: dark ? darkBlue : AppColors.AppBlue,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: context.h(4)),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: context.fs(12),
                    fontWeight: FontWeight.w400,
                    color: dark ? Colors.white : Colors.black87,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
