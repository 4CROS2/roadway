import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';

abstract interface class HomeRepository {
  Future<HomeSnapshot> load();
}
