import 'dart:math' as math;

import '../models/transport_location_model.dart';

class TransportLocationMatcher {
  static const double duplicateRadiusMetres = 120.0;

  static bool isSamePlace(
      TransportLocationModel first,
      TransportLocationModel second,
      ) {
    final double distanceMetres = _distanceMetres(
      first.latitude,
      first.longitude,
      second.latitude,
      second.longitude,
    );

    if (distanceMetres > duplicateRadiusMetres) {
      return false;
    }

    return _namesMatch(
      first.name,
      second.name,
    );
  }

  static bool _namesMatch(
      String first,
      String second,
      ) {
    final String firstName = _normaliseName(first);
    final String secondName = _normaliseName(second);

    if (firstName.isEmpty || secondName.isEmpty) {
      return false;
    }

    if (firstName == secondName) {
      return true;
    }

    final List<String> firstTokens = firstName.split(' ');
    final List<String> secondTokens = secondName.split(' ');

    if (_isTokenPrefix(firstTokens, secondTokens) ||
        _isTokenPrefix(secondTokens, firstTokens)) {
      return true;
    }

    final double similarity = _similarity(
      firstName,
      secondName,
    );

    return similarity >= 0.86;
  }

  static String _normaliseName(String value) {
    String text = value
        .split(',')
        .first
        .toLowerCase()
        .replaceAll('&', ' and ')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (text.isEmpty) {
      return text;
    }

    final List<String> tokens = text.split(' ');

    while (tokens.length > 1 &&
        (tokens.last == 'penang' || tokens.last == 'malaysia')) {
      tokens.removeLast();
    }

    text = tokens.join(' ');

    return text;
  }

  static bool _isTokenPrefix(
      List<String> shorter,
      List<String> longer,
      ) {
    if (shorter.length < 2 || shorter.length >= longer.length) {
      return false;
    }

    for (int index = 0; index < shorter.length; index++) {
      if (shorter[index] != longer[index]) {
        return false;
      }
    }

    return true;
  }

  static double _similarity(
      String first,
      String second,
      ) {
    final int longestLength = math.max(
      first.length,
      second.length,
    );

    if (longestLength == 0) {
      return 1.0;
    }

    final int distance = _levenshteinDistance(
      first,
      second,
    );

    return 1.0 - distance / longestLength;
  }

  static int _levenshteinDistance(
      String first,
      String second,
      ) {
    final List<int> previous =
    List<int>.generate(second.length + 1, (int index) => index);

    final List<int> current =
    List<int>.filled(second.length + 1, 0);

    for (int firstIndex = 1;
    firstIndex <= first.length;
    firstIndex++) {
      current[0] = firstIndex;

      for (int secondIndex = 1;
      secondIndex <= second.length;
      secondIndex++) {
        final int substitutionCost =
        first[firstIndex - 1] == second[secondIndex - 1] ? 0 : 1;

        current[secondIndex] = math.min(
          math.min(
            current[secondIndex - 1] + 1,
            previous[secondIndex] + 1,
          ),
          previous[secondIndex - 1] + substitutionCost,
        );
      }

      for (int index = 0; index < current.length; index++) {
        previous[index] = current[index];
      }
    }

    return previous[second.length];
  }

  static double _distanceMetres(
      double latitude1,
      double longitude1,
      double latitude2,
      double longitude2,
      ) {
    const double earthRadiusMetres = 6371000.0;

    final double lat1 = _radians(latitude1);
    final double lat2 = _radians(latitude2);
    final double deltaLatitude = _radians(latitude2 - latitude1);
    final double deltaLongitude = _radians(longitude2 - longitude1);

    final double a =
        math.sin(deltaLatitude / 2) * math.sin(deltaLatitude / 2) +
            math.cos(lat1) *
                math.cos(lat2) *
                math.sin(deltaLongitude / 2) *
                math.sin(deltaLongitude / 2);

    final double c = 2 * math.atan2(
      math.sqrt(a),
      math.sqrt(1 - a),
    );

    return earthRadiusMetres * c;
  }

  static double _radians(double value) {
    return value * math.pi / 180.0;
  }
}
