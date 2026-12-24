/// Model years a traveller can pick, newest first: next year's models
/// (already on sale) down to 1990.
List<int> modelYears(int currentYear) => <int>[
  for (int y = currentYear + 1; y >= 1990; y--) y,
];
