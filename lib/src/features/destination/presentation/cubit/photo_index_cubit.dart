import 'package:flutter_bloc/flutter_bloc.dart';

/// Which photo of a gallery is showing, shared by the carousel and the
/// full-screen viewer so closing the viewer lands on the same photo.
class PhotoIndexCubit extends Cubit<int> {
  PhotoIndexCubit({required this._count}) : super(0);

  final int _count;

  void show(int index) {
    final int clamped = index.clamp(0, _count - 1);
    if (clamped != state) emit(clamped);
  }
}
