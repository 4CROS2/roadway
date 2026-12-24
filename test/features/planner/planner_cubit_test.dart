import 'package:roadway/src/core/state/status.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/planner/presentation/cubit/planner_cubit.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

import 'planner_fakes.dart';

final DateTime now = DateTime(2026, 12, 23, 10);

Future<PlannerCubit> ready(
  FakePlannerRepository repository, {
  Vehicle? vehicle = qashqai,
}) async {
  final PlannerCubit cubit = PlannerCubit(
    repository: repository,
    vehicle: () async => vehicle,
    clock: () => now,
  );
  addTearDown(cubit.close);
  await cubit.start();
  return cubit;
}

void main() {
  test('starts at the traveller position and plans a one-way trip', () async {
    final FakePlannerRepository repository = FakePlannerRepository();
    final PlannerCubit cubit = await ready(repository);

    cubit
      ..locate(medellin.point)
      ..chooseDestination(guatape);
    expect(cubit.state.origin!.isCurrent, isTrue);
    expect(cubit.state.errors, isEmpty);

    await cubit.plan();

    expect(cubit.state.status, PlannerStatus.planned);
    expect(cubit.state.plan, tripPlan());
    final TripPlanRequest request = repository.planned.single;
    expect(request.departure, isNull, reason: 'null leaves now');
    expect(request.returnAt, isNull);
    expect(request.vehicle, qashqai);
  });

  test('shows what is missing instead of planning', () async {
    final FakePlannerRepository repository = FakePlannerRepository();
    final PlannerCubit cubit = await ready(repository, vehicle: null);

    expect(cubit.state.errorFor(PlannerField.destination), isNull);
    await cubit.plan();

    expect(repository.planned, isEmpty);
    expect(cubit.state.attempted, isTrue);
    expect(cubit.state.errorFor(PlannerField.origin), isNotNull);
    expect(
      cubit.state.errorFor(PlannerField.destination),
      'Elige a dónde vas.',
    );
    expect(cubit.state.errorFor(PlannerField.vehicle), contains('Perfil'));
  });

  test('validates the dates of a round trip', () async {
    final PlannerCubit cubit = await ready(FakePlannerRepository());
    cubit
      ..chooseOrigin(medellin)
      ..chooseDestination(guatape)
      ..setKind(TripKind.roundTrip);

    expect(cubit.state.returnAt, DateTime(2026, 12, 25, 16));
    expect(cubit.state.errors, isEmpty);

    cubit.setReturn(now.subtract(const Duration(hours: 1)));
    expect(
      cubit.state.errorFor(PlannerField.returnAt),
      'El regreso debe ser después de la salida.',
    );

    cubit.setDeparture(now.add(const Duration(days: 400)));
    expect(
      cubit.state.errorFor(PlannerField.departure),
      'Puedes planear hasta un año adelante.',
    );
    expect(
      cubit.state.returnAt,
      now.add(const Duration(days: 401)),
      reason: 'a return before the new departure moves a day after it',
    );

    cubit.setDeparture(now.subtract(const Duration(hours: 2)));
    expect(cubit.state.errorFor(PlannerField.departure), contains('ya pasó'));
  });

  test('a change to the trip drops results and late answers', () async {
    final FakePlannerRepository repository = FakePlannerRepository()
      ..gate = Completer<void>();
    final PlannerCubit cubit = await ready(repository);
    cubit
      ..chooseOrigin(medellin)
      ..chooseDestination(guatape);

    final Future<void> planning = cubit.plan();
    expect(cubit.state.status, PlannerStatus.planning);
    cubit.setKind(TripKind.roundTrip);
    repository.gate!.complete();
    await planning;

    expect(cubit.state.status, PlannerStatus.editing);
    expect(cubit.state.plan, isNull);
  });

  test('the position does not move a picked origin', () async {
    final PlannerCubit cubit = await ready(FakePlannerRepository());
    cubit
      ..chooseOrigin(guatape)
      ..locate(medellin.point);
    expect(cubit.state.origin, guatape);

    cubit.useCurrentLocation();
    expect(cubit.state.origin, PlannerPlace.current(medellin.point));
  });

  test('reports failures in Spanish, keeping the form', () async {
    final FakePlannerRepository repository = FakePlannerRepository()
      ..planAnswer = const PlannerFailure(PlannerFailureReason.noRoute);
    final PlannerCubit cubit = await ready(repository);
    cubit
      ..chooseOrigin(medellin)
      ..chooseDestination(guatape);

    await cubit.plan();

    expect(cubit.state.status, PlannerStatus.failure);
    expect(cubit.state.failure, PlannerFailureReason.noRoute);
    expect(cubit.state.failureMessage, contains('No encontramos una ruta'));
    expect(cubit.state.destination, guatape);

    repository.planAnswer = const PlannerFailure(PlannerFailureReason.offline);
    await cubit.plan();
    expect(cubit.state.failureMessage, contains('Sin conexión'));
  });

  test('compares options and saves the chosen ones both ways', () async {
    final FakePlannerRepository repository = FakePlannerRepository()
      ..planAnswer = tripPlan(roundTrip: true);
    final PlannerCubit cubit = await ready(repository);
    cubit
      ..chooseOrigin(medellin)
      ..chooseDestination(guatape)
      ..setKind(TripKind.roundTrip);
    await cubit.plan();

    cubit.selectOption(1);
    expect(cubit.state.outboundIndex, 1);
    cubit.showReturn(true);
    expect(cubit.state.shownLeg, tripPlan(roundTrip: true).inbound);
    expect(cubit.state.totalCost!.units, 42000 + 48000);

    await cubit.save();

    expect(cubit.state.saveStatus, Status.ready);
    final TripDraft draft = repository.saved.single;
    expect(draft.kind, TripKind.roundTrip);
    expect(draft.cost.units, 90000);
    expect(draft.returnAt, DateTime.utc(2026, 12, 26, 21));
    expect(draft.departure, DateTime.utc(2026, 12, 24, 13));
  });

  test('says clearly when saving trips is off', () async {
    final FakePlannerRepository repository = FakePlannerRepository()
      ..saveFailure = const PlannerFailure(PlannerFailureReason.tripsDisabled);
    final PlannerCubit cubit = await ready(repository);
    cubit
      ..chooseOrigin(medellin)
      ..chooseDestination(guatape);
    await cubit.plan();

    await cubit.save();

    expect(cubit.state.saveStatus, Status.failure);
    expect(cubit.state.saveMessage, contains('no está disponible'));
    expect(cubit.state.status, PlannerStatus.planned);
  });
}
