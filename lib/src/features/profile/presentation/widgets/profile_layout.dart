import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// A titled block of the profile, with an optional line under the title.
class ProfileSection extends StatelessWidget {
  const ProfileSection({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              title,
              style: text.titleLarge!.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle!,
                style: text.bodyMedium!.copyWith(color: palette.inkMuted),
              ),
            ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// The profile's card: a raised surface with soft corners.
class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: palette.raised(0.6),
      ),
      child: child,
    );
  }
}

/// A two-tone icon on a square of its own color at 12 %.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.tone, this.size = 40});

  final DuotoneIconData icon;
  final Color tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DuotoneIcon(
        icon,
        size: size * 0.55,
        color: tone,
        secondaryColor: tone.withValues(alpha: 0.35),
      ),
    );
  }
}

/// A row inside a [ProfileCard]: badge, title and detail, and a trailing
/// value or control. Tappable when [onPressed] is given.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    this.detail,
    this.value,
    this.trailing,
    this.onPressed,
    this.showChevron = true,
    this.titleColor,
  });

  final DuotoneIconData icon;
  final Color tone;
  final String title;
  final String? detail;

  /// A short value shown before the chevron, such as a price.
  final String? value;

  /// Replaces the value and chevron, such as a switch.
  final Widget? trailing;
  final VoidCallback? onPressed;

  /// Whether a tappable row ends in a chevron (it opens a page).
  final bool showChevron;

  /// The title's color, such as the error color for a destructive action.
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          IconBadge(icon, tone: tone),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: text.bodyLarge!.copyWith(
                    color: titleColor ?? palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    style: text.bodySmall!.copyWith(color: palette.inkMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (trailing != null)
            trailing!
          else ...<Widget>[
            if (value != null)
              Text(value!, style: text.figure.copyWith(color: palette.ink)),
            if (onPressed != null && showChevron) ...<Widget>[
              const SizedBox(width: 4),
              DuotoneIcon(
                RoadwayIcons.caretRight,
                size: 18,
                color: palette.inkMuted,
              ),
            ],
          ],
        ],
      ),
    );
    if (onPressed == null) return MergeSemantics(child: row);
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.98,
      semanticLabel: <String?>[title, value, detail].nonNulls.join(', '),
      child: row,
    );
  }
}

/// A hairline between rows of a card, inset past the badges.
class ProfileDivider extends StatelessWidget {
  const ProfileDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 54),
    child: Divider(height: 1, thickness: 1, color: context.palette.outline),
  );
}

/// Rows of the profile menu on one card, separated by hairlines.
class ProfileMenuGroup extends StatelessWidget {
  const ProfileMenuGroup({super.key, required this.rows, this.title});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Semantics(
                header: true,
                child: Text(
                  title!,
                  style: context.textTheme.labelLarge!.copyWith(
                    color: palette.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ProfileCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Column(
              children: <Widget>[
                for (int i = 0; i < rows.length; i++) ...<Widget>[
                  if (i > 0) const ProfileDivider(),
                  rows[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A page the profile menu opens: a round back button, a large title and
/// its content, with an optional bar pinned at the bottom.
class ProfileSubpage extends StatelessWidget {
  const ProfileSubpage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.bottomBar,
    this.actions = const <Widget>[],
  });

  final String title;

  /// Buttons at the top, across from the back button.
  final List<Widget> actions;
  final String? subtitle;
  final List<Widget> children;

  /// Pinned under the content, such as a save button.
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  8,
                  24,
                  bottomBar == null ? bottomInset + 24 : 24,
                ),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      _BackButton(onPressed: () => context.pop()),
                      const Spacer(),
                      ...actions,
                    ],
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: text.headlineMedium!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        subtitle!,
                        style: text.bodyMedium!.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  ...children,
                ],
              ),
            ),
            if (bottomBar != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(top: BorderSide(color: palette.outline)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 14, 24, 14 + bottomInset),
                  child: bottomBar,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.9,
      semanticLabel: 'Volver',
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: palette.surface,
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: palette.shadow.withValues(alpha: 0.14),
              offset: const Offset(0, 2),
              blurRadius: 6,
            ),
          ],
        ),
        child: AppGlyphIcon(
          AppGlyph.back,
          size: 20,
          color: palette.ink,
          accent: palette.routes.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}
