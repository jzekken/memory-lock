import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const navy = Color(0xFF0B1026);
const panel = Color(0xFF171E40);
const red = Color(0xFFFF4D6D);
const green = Color(0xFF3DFF8A);
const blue = Color(0xFF3DA9FF);
const yellow = Color(0xFFFFD23D);
const purple = Color(0xFFB26BFF);
const cyan = Color(0xFF3DF5FF);

/// Same order as the box: red, green, blue, yellow.
const boxColors = [red, green, blue, yellow];
const boxColorNames = ['Red', 'Green', 'Blue', 'Yellow'];
const boxWeights = [8, 4, 2, 1];

const avatars = {
  'fox': '🦊',
  'robot': '🤖',
  'cat': '🐱',
  'frog': '🐸',
  'ghost': '👻',
  'owl': '🦉',
};

TextStyle pixel(double size, [Color color = Colors.white]) =>
    GoogleFonts.pressStart2p(
        fontSize: size,
        color: color,
        height: 1.5,
        shadows: [Shadow(color: color.withValues(alpha: .6), blurRadius: 10)]);

ThemeData arcadeTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
        seedColor: purple, brightness: Brightness.dark, surface: navy),
    scaffoldBackgroundColor: navy,
  );
  return base.copyWith(
      textTheme: GoogleFonts.rubikTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(backgroundColor: navy));
}
