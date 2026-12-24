import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/profile/presentation/widgets/vehicle_summary_card.dart';

/// The traveller's vehicle, with the way to change it.
class VehiclePage extends StatelessWidget {
  const VehiclePage({super.key});

  @override
  Widget build(BuildContext context) {
    final ProfileCubit profile = sl<ProfileCubit>();
    return BlocProvider<ProfileCubit>.value(
      value: profile,
      child: Builder(
        builder: (BuildContext context) {
          final ProfileState state = context.watch<ProfileCubit>().state;
          return ProfileSubpage(
            title: 'Mi vehículo',
            subtitle: 'Con sus datos calculamos autonomía, paradas y costos.',
            children: <Widget>[
              const SizedBox(height: 16),
              VehicleSummaryCard(state: state, onRetry: profile.load),
            ],
          );
        },
      ),
    );
  }
}
