import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:roadway/src/core/constants/images.dart';
import 'package:roadway/src/features/shell/presentation/widgets/roadway_tab_bar.dart';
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
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      //backgroundColor: Colors.yellow,
      extendBody: true,
      body: widget.child,
      bottomNavigationBar: AnimatedSlide(
        offset: widget.showBar ? Offset.zero : const Offset(0, 1.6),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        child: IgnorePointer(
          ignoring: !widget.showBar,
          child: Padding(
            // iOS 26 floats the native tab bar over the home indicator, so it
            // takes only half of the bottom inset; the Flutter bar used
            // elsewhere clears the inset itself.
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
                .new(icon: .favorites, label: 'Perfil'),
                .new(label: 'Custom', iconAsset: AppImages.coffee.path),
                //.new(icon: .favorites, label: 'Favoritos'),
              ],
              selectedIndex: widget.child.currentIndex,
              onItemSelected: (int index) => widget.child.goBranch(index),
              customBuilder: (_, items, selected, onSelected) => RoadwayTabBar(
                items: items,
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
