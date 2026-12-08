import 'package:flutter/material.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/common_widgets/app_loader.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
class CustomDropdownSearch<T extends Object> extends StatefulWidget {
  final List<T> options;
  final String label;
  final String hint;
  final String? selectedValue;
  final void Function(T) onSelected;
  final String Function(T) displayStringForOption;
  final bool isLoading;
  final void Function(String)? onSearchChanged;
  final TextEditingController? searchController;

  const CustomDropdownSearch({
    super.key,
    required this.options,
    required this.label,
    required this.hint,
    required this.onSelected,
    required this.displayStringForOption,
    this.selectedValue,
    this.isLoading = false,
    this.onSearchChanged,
    this.searchController,
  });

  @override
  State<CustomDropdownSearch<T>> createState() => _CustomDropdownSearchState<T>();
}

class _CustomDropdownSearchState<T extends Object> extends State<CustomDropdownSearch<T>> {
  late TextEditingController _searchController;
  bool _isDropdownOpen = false;
  OverlayEntry? _overlayEntry;
  final GlobalKey _fieldKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _searchController = widget.searchController ?? TextEditingController();
  }

  @override
  void didUpdateWidget(CustomDropdownSearch<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // FIX: Schedule update after build phase completes
    if (_isDropdownOpen && oldWidget.options != widget.options) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _overlayEntry?.markNeedsBuild();
      });
    }
  }

  void _toggleDropdown() {
    if (_isDropdownOpen) {
      _closeDropdown();
    } else {
      _openDropdown();
    }
  }

  void _openDropdown() {
    if (_isDropdownOpen) return;
    setState(() => _isDropdownOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showOverlay());
  }

  void _closeDropdown() {
    if (!_isDropdownOpen) return;
    _overlayEntry?.remove();
    _overlayEntry = null;
    setState(() => _isDropdownOpen = false);
  }

  void _showOverlay() {
    final renderBox = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);
    final dropdownHeight = context.h(250);
    final dropdownGap = context.h(8);

    _overlayEntry = OverlayEntry(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _closeDropdown,
        child: Stack(
          children: [
            Positioned.fill(child: Container(color: Colors.transparent)),
            Positioned(
              left: offset.dx,
              top: offset.dy + size.height + dropdownGap,
              width: size.width,
              child: Material(
                elevation: 8,
                color: context.tBg(Colors.white),
                borderRadius: BorderRadius.circular(context.r(12)),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: dropdownHeight,
                  child: _DropdownContent<T>(
                    searchController: _searchController,
                    options: widget.options,
                    isLoading: widget.isLoading,
                    displayStringForOption: widget.displayStringForOption,
                    onSelected: (option) {
                      widget.onSelected(option);
                      _searchController.clear();
                      _closeDropdown();
                    },
                    onSearchChanged: widget.onSearchChanged,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  @override
  void dispose() {
    _overlayEntry?.remove();
    if (widget.searchController == null) {
      _searchController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          key: _fieldKey,
          onTap: _toggleDropdown,
          child: Container(
            padding: EdgeInsets.symmetric(vertical: context.h(4)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.selectedValue ?? widget.hint,
                    style: TextStyle(
                      fontSize: context.fs(15),
                      fontWeight: widget.selectedValue != null
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: widget.selectedValue != null
                          ? Colors.black
                          : const Color(0xffBCC1CA),
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                Icon(
                  _isDropdownOpen ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  color: context.tFg(Color(0xffBCC1CA)),
                  size: context.iconMedium,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// Separate widget to handle filtering and rebuilding
class _DropdownContent<T> extends StatefulWidget {
  final TextEditingController searchController;
  final List<T> options;
  final bool isLoading;
  final String Function(T) displayStringForOption;
  final void Function(T) onSelected;
  final void Function(String)? onSearchChanged;

  const _DropdownContent({
    super.key,
    required this.searchController,
    required this.options,
    required this.isLoading,
    required this.displayStringForOption,
    required this.onSelected,
    this.onSearchChanged,
  });

  @override
  State<_DropdownContent<T>> createState() => _DropdownContentState<T>();
}

class _DropdownContentState<T> extends State<_DropdownContent<T>> {
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _searchText = widget.searchController.text;
    widget.searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    setState(() {
      _searchText = widget.searchController.text;
    });
    widget.onSearchChanged?.call(_searchText);
  }

  @override
  void didUpdateWidget(_DropdownContent<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // FIX: Update when options change
    if (oldWidget.options != widget.options) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.searchController.removeListener(_onSearchChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final input = _searchText.toLowerCase().trim();

    final filteredOptions = widget.options.where((option) {
      final displayText = widget.displayStringForOption(option).toLowerCase();
      return input.isEmpty || displayText.contains(input);
    }).toList();

    return Column(
      children: [
        SizedBox(
          height: context.h(48),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: context.w(12)),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.tLine(Colors.grey.shade200))),
              color: context.tBg(Colors.grey.shade50),
            ),
            child: Row(
              children: [
                Icon(Icons.search, size: context.iconSmall, color: context.tFg(Colors.grey.shade500)),
                SizedBox(width: context.w(8)),
                Expanded(
                  child: TextField(
                    controller: widget.searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search...',
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    style: TextStyle(fontSize: context.fs(14)),
                  ),
                ),
              ],
            ),
          ),
        ),

        Expanded(
          child: widget.isLoading
              ? const AppLoadingView.compact(message: 'Loading options…')
              : filteredOptions.isEmpty
              ? const Center(child: Text("No results found"))
              : ListView.builder(
            padding: EdgeInsets.zero,
            physics: const BouncingScrollPhysics(),
            itemCount: filteredOptions.length,
            itemBuilder: (context, index) {
              final option = filteredOptions[index];
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => widget.onSelected(option),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.w(16),
                      vertical: context.h(12),
                    ),
                    child: Text(
                      widget.displayStringForOption(option),
                      style: TextStyle(fontSize: context.fs(14)),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}