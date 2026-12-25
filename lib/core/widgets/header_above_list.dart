import 'package:flutter/material.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';

/// A page whose [header], such as a search field with its chips, stands still
/// above a list.
///
/// On a short screen, a phone on its side, the header would leave the list
/// next to nothing. There it scrolls away together with the list.
class HeaderAboveList extends StatefulWidget {
  const HeaderAboveList({
    super.key,
    required this.header,
    required this.slivers,
    this.isLoading = false,
    this.itemCount,
    this.keyboardDismissBehavior,
  });

  final Widget header;

  /// The list, or what is shown in its place.
  final List<Widget> slivers;

  /// Whether the list is still to come. It has a scroll view of its own then:
  /// the place where the reader was would be lost in one that is too short.
  final bool isLoading;

  /// Items of the list, for a screen reader.
  final int? itemCount;
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  @override
  State<HeaderAboveList> createState() => _HeaderAboveListState();
}

class _HeaderAboveListState extends State<HeaderAboveList> {
  // Both move to another parent when the phone is turned. With these the list
  // stays where it was, and the search field keeps the keyboard.
  final _header = GlobalKey();
  final _list = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final isShort = ResponsiveLayout.isShort(context);
    final header = KeyedSubtree(key: _header, child: widget.header);
    final list = CustomScrollView(
      key: widget.isLoading ? null : _list,
      restorationId: widget.isLoading ? null : 'list',
      semanticChildCount: widget.itemCount,
      keyboardDismissBehavior: widget.keyboardDismissBehavior,
      slivers: [
        if (isShort) SliverToBoxAdapter(child: header),
        ...widget.slivers,
      ],
    );
    if (isShort) return list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(child: list),
      ],
    );
  }
}
