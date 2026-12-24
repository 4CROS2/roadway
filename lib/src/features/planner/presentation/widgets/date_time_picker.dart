import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoButton,
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        showCupertinoModalPopup;
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';

/// Asks for a date and time between [first] and [last] with the platform's
/// own pickers: the wheel on iOS, the calendar and the clock elsewhere.
/// Returns null when dismissed.
Future<DateTime?> pickDateTime(
  BuildContext context, {
  required String title,
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) {
  final DateTime start = initial.isBefore(first)
      ? first
      : initial.isAfter(last)
      ? last
      : initial;
  return switch (Theme.of(context).platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => _pickCupertino(
      context,
      title: title,
      initial: start,
      first: first,
      last: last,
    ),
    _ => _pickMaterial(
      context,
      title: title,
      initial: start,
      first: first,
      last: last,
    ),
  };
}

Future<DateTime?> _pickMaterial(
  BuildContext context, {
  required String title,
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) async {
  final DateTime? day = await showDatePicker(
    context: context,
    helpText: title,
    initialDate: initial,
    firstDate: DateTime(first.year, first.month, first.day),
    lastDate: last,
  );
  if (day == null || !context.mounted) return null;
  final TimeOfDay? time = await showTimePicker(
    context: context,
    helpText: 'Hora',
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(day.year, day.month, day.day, time.hour, time.minute);
}

Future<DateTime?> _pickCupertino(
  BuildContext context, {
  required String title,
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) {
  // The wheel reports every turn; the sheet keeps the last until "Listo".
  DateTime chosen = initial;
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (BuildContext context) {
      final RoadwayPalette palette = context.palette;
      return Container(
        height: 320,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        title,
                        style: context.textTheme.titleMedium!.copyWith(
                          color: palette.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    CupertinoButton(
                      onPressed: () => Navigator.of(context).pop(chosen),
                      child: Text(
                        'Listo',
                        style: TextStyle(
                          color: palette.routes,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.dateAndTime,
                  initialDateTime: initial,
                  minimumDate: first,
                  maximumDate: last,
                  onDateTimeChanged: (DateTime value) => chosen = value,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
