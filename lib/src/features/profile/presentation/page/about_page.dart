import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/about_section.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';

/// The app's version and the credits for its data and art.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      bloc: sl<ProfileCubit>(),
      buildWhen: (ProfileState a, ProfileState b) => a.version != b.version,
      builder: (BuildContext context, ProfileState state) => ProfileSubpage(
        title: 'Acerca de',
        children: <Widget>[
          const SizedBox(height: 16),
          AboutSection(version: state.version),
        ],
      ),
    );
  }
}
