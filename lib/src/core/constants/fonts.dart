enum AppFonts {
  lexend(family: 'Lexend', asset: 'assets/fonts/Lexend-VariableFont.ttf');

  const AppFonts({required this.family, required this.asset});

  final String family;

  /// The font file, for native views that draw with the same font.
  final String asset;
}
