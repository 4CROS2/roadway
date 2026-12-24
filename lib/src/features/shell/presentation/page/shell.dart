import 'dart:ui' as ui;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/constants/images.dart';
import 'package:roadway/src/features/shell/presentation/cubit/tab_history_cubit.dart';
import 'package:roadway/src/features/shell/presentation/widgets/roadway_tab_bar.dart';
import 'package:roadway_icons/roadway_icons.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';

class Shell extends StatefulWidget {
  const Shell({super.key, required this.child, this.showBar = true});
  final StatefulNavigationShell child;

  /// False while a detail screen covers the tab, sliding the bar away.
  final bool showBar;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final TabHistoryCubit _history = sl<TabHistoryCubit>();

  @override
  void didUpdateWidget(covariant Shell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A tab opened from inside a screen (context.go to another branch)
    // follows the same history rules as a tap on the bar.
    _history.select(widget.child.currentIndex);
  }

  void _onTab(int index) {
    if (index == widget.child.currentIndex) {
      // Tapping the open tab goes back to its first screen.
      widget.child.goBranch(index, initialLocation: true);
    } else {
      _history.select(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TabHistoryCubit, TabHistoryState>(
      bloc: _history,
      listenWhen: (TabHistoryState before, TabHistoryState now) =>
          before.current != now.current,
      listener: (BuildContext context, TabHistoryState history) {
        if (history.current != widget.child.currentIndex) {
          widget.child.goBranch(history.current);
        }
      },
      builder: (BuildContext context, TabHistoryState history) => PopScope(
        // Back on a tab other than home returns along the history; on home
        // it leaves the app. Screens inside a tab pop first on their own.
        canPop: !history.canGoBack,
        onPopInvokedWithResult: (bool didPop, Object? _) {
          if (!didPop) _history.back();
        },
        child: _scaffold(context),
      ),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      extendBody: true,
      // With extendBody the bar's height is added to the body's bottom
      // padding. A detail screen hides the bar, so it gets back the system
      // inset alone and its own bottom bar sits where it should.
      body: Builder(
        builder: (BuildContext context) {
          final MediaQueryData media = MediaQuery.of(context);
          // The system's own inset (home indicator, gesture bar), read from
          // the view: ancestors may already have adjusted the media query.
          final ui.FlutterView view = View.of(context);
          final double system = view.viewPadding.bottom / view.devicePixelRatio;
          return MediaQuery(
            data: widget.showBar
                ? media
                : media.copyWith(
                    padding: media.padding.copyWith(bottom: system),
                  ),
            child: widget.child,
          );
        },
      ),
      // The Flutter bar floats as a capsule over the content (extendBody lets
      // the content run behind it), so the body's bottom padding covers the
      // capsule and its margin: RoadwayTabBar.extentFor(system inset).
      bottomNavigationBar: AnimatedSlide(
        offset: widget.showBar ? Offset.zero : const Offset(0, 1.4),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        child: IgnorePointer(
          ignoring: !widget.showBar,
          child: Padding(
            // iOS 26 floats the native tab bar over the home indicator, so it
            // takes only half of the bottom inset; the floating Flutter bar
            // used elsewhere keeps its own margin above the inset.
            padding: EdgeInsets.only(
              bottom: Theme.of(context).platform == TargetPlatform.iOS
                  ? MediaQuery.viewPaddingOf(context).bottom / 2
                  : 0,
            ),
            child: NativeNavigationBar(
              items: <NativeNavigationItem>[
                NativeNavigationItem(
                  label: 'Inicio',
                  icon: NativeNavigationIcon.home,
                ),
                NativeNavigationItem(
                  label: 'Buscar',
                  icon: NativeNavigationIcon.search,
                ),
                .new(icon: .profile, label: 'Perfil'),
                .new(label: 'Custom', iconAsset: AppImages.coffee.path),
                //.new(icon: .favorites, label: 'Favoritos'),
              ],
              selectedIndex: widget.child.currentIndex,
              onItemSelected: _onTab,
              customBuilder: (_, items, selected, onSelected) => RoadwayTabBar(
                items: items,
                icons: const <DuotoneIconData?>[
                  RoadwayIcons.house,
                  RoadwayIcons.search,
                  RoadwayIcons.userCircle,
                  RoadwayIcons.coffee,
                ],
                selectedIndex: selected,
                onSelected: onSelected,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
