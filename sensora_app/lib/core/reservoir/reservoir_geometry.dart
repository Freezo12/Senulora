import 'dart:math' as math;

// A distancia e medida a partir da face do transdutor ate a agua.
// Todas as dimensoes sao internas, em cm. Volumes em litros.
enum ReservoirShape { rectangular, verticalCylinder, cone, truncatedCone }

class ReservoirGeometry {
  const ReservoirGeometry({
    required this.shape,
    required this.heightCm,
    required this.sensorToBottomCm,
    this.widthCm,
    this.lengthCm,
    this.diameterCm,
    this.bottomDiameterCm,
    this.topDiameterCm,
    this.coneTipUp = false,
  });

  final ReservoirShape shape;
  final double heightCm;
  final double sensorToBottomCm;
  final double? widthCm;
  final double? lengthCm;
  final double? diameterCm;
  final double? bottomDiameterCm;
  final double? topDiameterCm;
  final bool coneTipUp;

  bool get isValid {
    if (!_positive(heightCm) || !_positive(sensorToBottomCm)) return false;
    switch (shape) {
      case ReservoirShape.rectangular:
        return _positive(widthCm) && _positive(lengthCm);
      case ReservoirShape.verticalCylinder:
      case ReservoirShape.cone:
        return _positive(diameterCm);
      case ReservoirShape.truncatedCone:
        return _positive(bottomDiameterCm) && _positive(topDiameterCm);
    }
  }

  double? get capacityLiters => isValid ? _volumeCm3(heightCm) / 1000 : null;

  ReservoirEstimate? estimate(double distanceCm) {
    if (!isValid || !distanceCm.isFinite || distanceCm <= 0) return null;
    final h = (sensorToBottomCm - distanceCm).clamp(0.0, heightCm).toDouble();
    final capacity = capacityLiters!;
    if (capacity <= 0 || !capacity.isFinite) return null;
    final liters = _volumeCm3(h) / 1000;
    return ReservoirEstimate(
      distanceCm: distanceCm,
      waterHeightCm: h,
      volumeLiters: liters,
      capacityLiters: capacity,
      percent: (100 * liters / capacity).clamp(0.0, 100.0).toDouble(),
    );
  }

  double _volumeCm3(double h) {
    switch (shape) {
      case ReservoirShape.rectangular:
        return widthCm! * lengthCm! * h;
      case ReservoirShape.verticalCylinder:
        final r = diameterCm! / 2;
        return math.pi * r * r * h;
      case ReservoirShape.cone:
        final r = diameterCm! / 2;
        final bottom = coneTipUp ? r : 0.0;
        final top = coneTipUp ? 0.0 : r;
        return _taperedVolume(h, bottom, top);
      case ReservoirShape.truncatedCone:
        return _taperedVolume(h, bottomDiameterCm! / 2, topDiameterCm! / 2);
    }
  }

  double _taperedVolume(double h, double bottomRadius, double topRadius) {
    if (h <= 0) return 0;
    final atWaterline =
        bottomRadius + (topRadius - bottomRadius) * h / heightCm;
    return math.pi *
        h /
        3 *
        (bottomRadius * bottomRadius +
            bottomRadius * atWaterline +
            atWaterline * atWaterline);
  }

  static bool _positive(double? v) => v != null && v.isFinite && v > 0;
}

class ReservoirEstimate {
  const ReservoirEstimate({
    required this.distanceCm,
    required this.waterHeightCm,
    required this.volumeLiters,
    required this.capacityLiters,
    required this.percent,
  });

  final double distanceCm;
  final double waterHeightCm;
  final double volumeLiters;
  final double capacityLiters;
  final double percent;
}
