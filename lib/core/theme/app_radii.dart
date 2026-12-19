import 'package:flutter/material.dart';

/// Shared corners for surfaces, interactive controls and small labels.
abstract final class AppRadii {
  static const panel = BorderRadius.all(Radius.circular(8));
  static const control = BorderRadius.all(Radius.circular(6));
  static const badge = BorderRadius.all(Radius.circular(4));
  static const sheet = BorderRadius.vertical(top: Radius.circular(12));
}
