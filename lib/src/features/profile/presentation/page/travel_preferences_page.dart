import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/cubit/travel_preferences_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/profile/presentation/widgets/travel_preferences_section.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// Energy price, toll category and tolls to avoid.
class TravelPreferencesPage extends StatelessWidget {
  const TravelPreferencesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<ProfileCubit, ProfileState, EnergySource>(
      bloc: sl<ProfileCubit>(),
      selector: (ProfileState state) =>
          state.vehicle?.energy ?? EnergySource.gasoline,
      builder: (BuildContext context, EnergySource energy) => ProfileSubpage(
        title: 'Preferencias de viaje',
        subtitle:
            'Con ellas estimamos el costo de cada viaje. Se guardan en este '
            'teléfono.',
        children: <Widget>[
          const SizedBox(height: 16),
          TravelPreferencesSection(
            cubit: sl<TravelPreferencesCubit>(),
            energy: energy,
          ),
        ],
      ),
    );
  }
}
