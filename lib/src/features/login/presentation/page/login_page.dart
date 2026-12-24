import 'dart:math' as math;

import 'package:flutter/rendering.dart'
    show OverScrollHeaderStretchConfiguration;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/network_photo.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/auth/presentation/widgets/auth_failure_note.dart';
import 'package:roadway/src/features/auth/presentation/widgets/auth_photo.dart';
import 'package:roadway/src/features/auth/presentation/widgets/code_field.dart';
import 'package:roadway/src/features/login/presentation/cubit/login_cubit.dart';
import 'package:roadway_icons/roadway_icons.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LoginCubit>(
      create: (_) =>
          LoginCubit(usecase: sl<AuthUsecase>(), session: sl<SessionCubit>()),
      child: const _LoginView(),
    );
  }
}

class _LoginView extends StatelessWidget {
  const _LoginView();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final MediaQueryData media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      body: CustomScrollView(
        // The platform's own overscroll: bounce on iOS, stretch on Android.
        // Either way the cover stretches into it instead of leaving a gap.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        slivers: <Widget>[
          SliverPersistentHeader(
            pinned: true,
            delegate: _CoverDelegate(
              topInset: media.padding.top,
              // A third of the screen at most: the form and the providers
              // stay above the fold on shorter phones and larger text.
              height: (media.size.height * 0.3).clamp(220.0, 320.0),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(24, 4, 24, media.padding.bottom + 24),
            sliver: const SliverToBoxAdapter(child: _LoginForm()),
          ),
        ],
      ),
    );
  }
}

/// The cover photo: stretches when pulled past the top, drifts slower than
/// the page when scrolled (parallax), fades into the form through a mask, and
/// collapses to a plain bar under the status bar so the clock stays legible.
final class _CoverDelegate extends SliverPersistentHeaderDelegate {
  const _CoverDelegate({required this.topInset, required this.height});

  final double topInset;

  final double height;

  @override
  double get maxExtent => height + topInset;

  @override
  double get minExtent => topInset;

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    // 0 fully open, 1 collapsed under the status bar.
    final double collapse = (shrinkOffset / (maxExtent - minExtent)).clamp(
      0.0,
      1.0,
    );
    final bool photoBehindStatusBar = collapse < 0.85;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Over the photo the icons are white; collapsed, they follow the page.
      value:
          photoBehindStatusBar ||
              Theme.of(context).brightness == Brightness.dark
          ? _overlay(SystemUiOverlayStyle.light, context)
          : _overlay(SystemUiOverlayStyle.dark, context),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Taller than maxExtent while stretched by the overscroll.
          final double height = constraints.maxHeight;
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: <Widget>[
              ColoredBox(color: palette.background),
              // Clipped to the header: as it collapses the photo is cut at
              // its bottom edge and the mask fades that edge, so nothing
              // spills over the form scrolling under it.
              Positioned.fill(
                child: ClipRect(
                  child: Opacity(
                    opacity: 1 - collapse * collapse,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (Rect bounds) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: <double>[0, 0.6, 1],
                        colors: <Color>[
                          Color(0xFFFFFFFF),
                          Color(0xFFFFFFFF),
                          Color(0x00FFFFFF),
                        ],
                      ).createShader(bounds),
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: 0,
                        maxHeight: double.infinity,
                        child: Transform(
                          // Parallax: the photo drifts at 60 % of the scroll
                          // and comes slightly closer as the cover collapses,
                          // so it reads as depth, not as a slower slide.
                          alignment: Alignment.topCenter,
                          transform: Matrix4.identity()
                            ..translateByDouble(0, -shrinkOffset * 0.6, 0, 1)
                            ..scaleByDouble(
                              1 + collapse * 0.12,
                              1 + collapse * 0.12,
                              1,
                              1,
                            ),
                          child: SizedBox(
                            height: math.max(height, maxExtent),
                            width: constraints.maxWidth,
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                NetworkPhoto(
                                  photo: authCover.photo,
                                  semanticLabel: authCover.description,
                                ),
                                // Keeps the status bar and wordmark legible on
                                // bright skies.
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.center,
                                      colors: <Color>[
                                        Colors.black.withValues(alpha: 0.38),
                                        Colors.black.withValues(alpha: 0),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 16,
                top: topInset + 18 - shrinkOffset * 0.5,
                child: Opacity(
                  opacity: (1 - collapse * 2.2).clamp(0.0, 1.0),
                  child: Row(
                    children: <Widget>[
                      Text(
                        'ROADWAY',
                        style: text.wordmark.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CoverDelegate oldDelegate) =>
      oldDelegate.topInset != topInset || oldDelegate.height != height;
}

class _LoginForm extends StatelessWidget {
  const _LoginForm();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final LoginCubit cubit = context.read<LoginCubit>();
    return Builder(
      builder: (BuildContext context) {
        final LoginState state = context.watch<LoginCubit>().state;

        // Sign in with Apple only on Apple devices.
        final bool apple = Theme.of(context).platform == TargetPlatform.iOS;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              state.awaitingCode
                  ? 'Revisa tu correo'
                  // Broken by hand: two even lines, never an orphan word.
                  : 'Tu próximo viaje\nempieza aquí',
              style: text.headlineSmall!.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              state.awaitingCode
                  ? 'Te enviamos un código de 6 dígitos a ${state.challenge!.email}.'
                  : 'Inicia sesión para ver tus viajes, tu vehículo y lo que '
                        'cuesta cada ruta.',
              style: text.bodyLarge!.copyWith(color: palette.inkMuted),
            ),
            const SizedBox(height: 28),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder:
                    (Widget child, Animation<double> animation) =>
                        FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.04, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                child: KeyedSubtree(
                  key: ValueKey<bool>(state.awaitingCode),
                  child: state.awaitingCode
                      ? const _CodeStep()
                      : const _SignInForm(),
                ),
              ),
            ),
            if (state.failure != null) ...<Widget>[
              const SizedBox(height: 14),
              AuthFailureNote(state.failure!),
            ],
            if (!state.awaitingCode) ...<Widget>[
              const SizedBox(height: 28),
              const LabelledDivider('o continúa con'),
              const SizedBox(height: 20),
              if (apple) ...<Widget>[
                OutlinedActionButton(
                  label: 'Continuar con Apple',
                  icon: const DuotoneIcon(RoadwayIcons.appleLogo),
                  busy: state.busy == LoginAction.apple,
                  onPressed: () => cubit.signInWith(SocialProvider.apple),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedActionButton(
                label: 'Continuar con Google',
                icon: const DuotoneIcon(RoadwayIcons.googleLogo),
                busy: state.busy == LoginAction.google,
                onPressed: () => cubit.signInWith(SocialProvider.google),
              ),
              const SizedBox(height: 32),
              _InlineAction(
                lead: '¿Primera vez en Roadway?',
                action: 'Crea tu cuenta',
                onPressed: () => context.push('/register'),
              ),
              const SizedBox(height: 28),
              Text(
                'Foto de portada: ${authCover.photo.author} en Unsplash',
                textAlign: TextAlign.center,
                style: text.labelSmall!.copyWith(color: palette.inkMuted),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Email with a password or with a one-time code: one form. Switching
/// methods only folds the password away and swaps the button and the hint,
/// so the email field (and what is typed in it) never moves.
class _SignInForm extends StatefulWidget {
  const _SignInForm();

  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  static const Duration _duration = Duration(milliseconds: 320);

  /// Keeps the email when coming back from the code entry.
  late final TextEditingController _email = TextEditingController(
    text: context.read<LoginCubit>().state.email,
  );

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LoginCubit cubit = context.read<LoginCubit>();
    final LoginState state = context.watch<LoginCubit>().state;
    final bool password = state.method == LoginMethod.password;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          RoadwayTextField(
            label: 'Correo',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: password
                ? TextInputAction.next
                : TextInputAction.send,
            autofillHints: const <String>[
              AutofillHints.email,
              AutofillHints.username,
            ],
            onChanged: cubit.emailChanged,
            onSubmitted: password ? null : (_) => cubit.sendCode(),
            errorText: state.emailError,
          ),
          // The password folds away from under the email.
          ClipRect(
            child: AnimatedSize(
              duration: _duration,
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedOpacity(
                duration: _duration,
                curve: password ? Curves.easeIn : Curves.easeOut,
                opacity: password ? 1 : 0,
                child: password
                    ? Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: _PasswordField(
                          onChanged: cubit.passwordChanged,
                          onSubmitted: (_) => cubit.signIn(),
                          errorText: state.passwordError,
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: password ? 'Iniciar sesión' : 'Enviarme un código',
            busy:
                state.busy ==
                (password ? LoginAction.password : LoginAction.sendCode),
            onPressed: password ? cubit.signIn : cubit.sendCode,
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: _duration,
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: password
                ? _InlineAction(
                    key: const ValueKey<String>('to-code'),
                    lead: '¿Olvidaste tu contraseña?',
                    action: 'Usa un código',
                    onPressed: cubit.useCode,
                  )
                : _InlineAction(
                    key: const ValueKey<String>('to-password'),
                    lead: '¿Recuerdas tu contraseña?',
                    action: 'Úsala',
                    onPressed: cubit.usePassword,
                  ),
          ),
        ],
      ),
    );
  }
}

class _CodeStep extends StatelessWidget {
  const _CodeStep();

  @override
  Widget build(BuildContext context) {
    final LoginCubit cubit = context.read<LoginCubit>();
    final LoginState state = context.watch<LoginCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CodeField(
          length: LoginCubit.codeLength,
          value: state.code,
          onChanged: cubit.codeChanged,
          enabled: state.busy == null,
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Entrar',
          busy: state.busy == LoginAction.verifyCode,
          onPressed: state.code.length == LoginCubit.codeLength
              ? cubit.verifyCode
              : null,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            _TextAction(
              label: 'Usar otro correo',
              onPressed: cubit.changeEmail,
            ),
            _TextAction(
              label: 'Reenviar código',
              onPressed: state.busy == null ? cubit.sendCode : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// Password with a show/hide toggle. Whether it shows is a detail of this
/// field alone, not of the sign-in.
class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.onChanged,
    required this.onSubmitted,
    required this.errorText,
  });

  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final String? errorText;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return RoadwayTextField(
      label: 'Contraseña',
      obscureText: !_visible,
      textInputAction: TextInputAction.done,
      autofillHints: const <String>[AutofillHints.password],
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      errorText: widget.errorText,
      trailing: IconButton(
        tooltip: _visible ? 'Ocultar contraseña' : 'Mostrar contraseña',
        icon: DuotoneIcon(
          _visible ? RoadwayIcons.eyeSlash : RoadwayIcons.eye,
          color: context.palette.inkMuted,
        ),
        onPressed: () => setState(() => _visible = !_visible),
      ),
    );
  }
}

/// A muted lead-in and an underlined action, centred, wrapping as one
/// paragraph on narrow screens. The whole line is the tap target.
class _InlineAction extends StatelessWidget {
  const _InlineAction({
    super.key,
    required this.lead,
    required this.action,
    required this.onPressed,
  });

  final String lead;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Semantics(
      button: true,
      label: '$lead $action',
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Text.rich(
            TextSpan(
              text: '$lead ',
              children: <InlineSpan>[
                TextSpan(
                  text: action,
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: palette.inkMuted),
          ),
        ),
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: context.palette.ink,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        textStyle: context.textTheme.bodyMedium!.copyWith(
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
        ),
      ),
      child: Text(label),
    );
  }
}

/// Android's gesture bar draws over the page instead of a grey strip.
SystemUiOverlayStyle _overlay(SystemUiOverlayStyle base, BuildContext context) {
  final bool dark = Theme.of(context).brightness == Brightness.dark;
  return base.copyWith(
    systemNavigationBarColor: const Color(0x00000000),
    systemNavigationBarDividerColor: const Color(0x00000000),
    systemNavigationBarIconBrightness: dark
        ? Brightness.light
        : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}
