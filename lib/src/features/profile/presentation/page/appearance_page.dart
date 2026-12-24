import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/profile/presentation/widgets/theme_mode_picker.dart';

/// Light, dark or following the phone.
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProfileSubpage(
      title: 'Apariencia',
      subtitle: 'Automático sigue el modo de tu teléfono.',
      children: <Widget>[SizedBox(height: 16), ThemeModePicker()],
    );
  }
}
