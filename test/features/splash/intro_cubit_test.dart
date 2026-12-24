import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/splash/presentation/cubit/intro_cubit.dart';

void main() {
  late StreamController<bool> readiness;

  setUp(() => readiness = StreamController<bool>.broadcast());
  tearDown(() => readiness.close());

  blocTest<IntroCubit, IntroState>(
    'leaves once played and the app is ready',
    build: () => IntroCubit(appReady: false, readiness: readiness.stream),
    act: (IntroCubit cubit) async {
      cubit.played();
      readiness.add(true);
    },
    expect: () => const <IntroState>[
      IntroState(played: true),
      IntroState(status: IntroStatus.leaving, played: true, appReady: true),
    ],
  );

  blocTest<IntroCubit, IntroState>(
    'waits for the animation when the app is ready first',
    build: () => IntroCubit(appReady: false, readiness: readiness.stream),
    act: (IntroCubit cubit) async {
      readiness.add(true);
      await Future<void>.delayed(Duration.zero);
      cubit.played();
    },
    expect: () => const <IntroState>[
      IntroState(appReady: true),
      IntroState(status: IntroStatus.leaving, played: true, appReady: true),
    ],
  );

  blocTest<IntroCubit, IntroState>(
    'goes away when the exit animation ends',
    build: () => IntroCubit(appReady: true, readiness: readiness.stream),
    act: (IntroCubit cubit) => cubit
      ..played()
      ..left(),
    expect: () => const <IntroState>[
      IntroState(status: IntroStatus.leaving, played: true, appReady: true),
      IntroState(status: IntroStatus.done, played: true, appReady: true),
    ],
  );

  blocTest<IntroCubit, IntroState>(
    'a slow session check never holds the intro past the wait',
    build: () => IntroCubit(
      appReady: false,
      readiness: readiness.stream,
      maxWait: const Duration(milliseconds: 50),
    ),
    act: (IntroCubit cubit) => cubit.played(),
    wait: const Duration(milliseconds: 80),
    expect: () => const <IntroState>[
      IntroState(played: true),
      IntroState(status: IntroStatus.leaving, played: true, appReady: true),
    ],
  );
}
