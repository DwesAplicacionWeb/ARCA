/// Categorías del conversor de unidades offline.
enum ConverterCategory {
  distance('Distancias'),
  temperature('Temperaturas'),
  weight('Pesos'),
  volume('Volúmenes');

  const ConverterCategory(this.label);
  final String label;
}

/// Conversor de unidades 100 % offline sin dependencias externas.
abstract final class UnitConverter {
  static const Map<String, double> _distanceToMeters = <String, double>{
    'm': 1.0,
    'km': 1000.0,
    'cm': 0.01,
    'mi': 1609.344,
    'ft': 0.3048,
    'yd': 0.9144,
  };

  static const Map<String, double> _weightToKg = <String, double>{
    'g': 0.001,
    'kg': 1.0,
    'lb': 0.45359237,
    'oz': 0.028349523125,
  };

  static const Map<String, double> _volumeToLiters = <String, double>{
    'ml': 0.001,
    'L': 1.0,
    'gal (US)': 3.785411784,
    'oz líq.': 0.0295735295625,
  };

  static const List<String> temperatureUnits = <String>['°C', '°F', 'K'];

  static List<String> unitsFor(ConverterCategory category) {
    return switch (category) {
      ConverterCategory.distance => _distanceToMeters.keys.toList(),
      ConverterCategory.temperature => temperatureUnits,
      ConverterCategory.weight => _weightToKg.keys.toList(),
      ConverterCategory.volume => _volumeToLiters.keys.toList(),
    };
  }

  static double convert({
    required ConverterCategory category,
    required double value,
    required String from,
    required String to,
  }) {
    if (from == to) return value;
    return switch (category) {
      ConverterCategory.distance =>
        value * _distanceToMeters[from]! / _distanceToMeters[to]!,
      ConverterCategory.weight =>
        value * _weightToKg[from]! / _weightToKg[to]!,
      ConverterCategory.volume =>
        value * _volumeToLiters[from]! / _volumeToLiters[to]!,
      ConverterCategory.temperature => _convertTemperature(value, from, to),
    };
  }

  static double _convertTemperature(double value, String from, String to) {
    final double celsius = switch (from) {
      '°F' => (value - 32.0) * 5.0 / 9.0,
      'K' => value - 273.15,
      _ => value,
    };
    return switch (to) {
      '°F' => celsius * 9.0 / 5.0 + 32.0,
      'K' => celsius + 273.15,
      _ => celsius,
    };
  }
}
