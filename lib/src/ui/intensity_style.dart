import 'package:flutter/material.dart';

Color intensityColor(int intensity) {
  if (intensity <= 2) {
    return const Color(0xFF5D9C8C);
  }
  if (intensity <= 4) {
    return const Color(0xFF4F85A3);
  }
  if (intensity <= 6) {
    return const Color(0xFFD89B2E);
  }
  if (intensity <= 8) {
    return const Color(0xFFCC6B37);
  }
  return const Color(0xFFB54A38);
}
