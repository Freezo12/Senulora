import '../../../core/reservoir/reservoir_math.dart';

/// Traducao entre campos do formulario e modelo de dominio; sem Widgets.
class ReservoirFormMapper {
  const ReservoirFormMapper._();

  static double? _read(Map<String, String> fields, String name) {
    final text = (fields[name] ?? '').trim().replaceAll(',', '.');
    return text.isEmpty ? null : double.tryParse(text);
  }

  static ReservoirGeometry fromFields({
    required ReservoirShape shape,
    required bool coneTipUp,
    required Map<String, String> values,
  }) => ReservoirGeometry(
    shape: shape,
    heightCm: _read(values, 'height') ?? 0,
    sensorToBottomCm: _read(values, 'sensor') ?? 0,
    widthCm: shape == ReservoirShape.rectangular ? _read(values, 'width') : null,
    lengthCm: shape == ReservoirShape.rectangular ? _read(values, 'length') : null,
    diameterCm:
        shape == ReservoirShape.verticalCylinder || shape == ReservoirShape.cone
            ? _read(values, 'diameter')
            : null,
    bottomDiameterCm: shape == ReservoirShape.truncatedCone
        ? _read(values, 'bottom')
        : null,
    topDiameterCm: shape == ReservoirShape.truncatedCone
        ? _read(values, 'top')
        : null,
    coneTipUp: shape == ReservoirShape.cone && coneTipUp,
  );

  static Map<String, String> toFields(ReservoirGeometry geometry) => {
    'height': _number(geometry.heightCm),
    'sensor': _number(geometry.sensorToBottomCm),
    'width': _number(geometry.widthCm),
    'length': _number(geometry.lengthCm),
    'diameter': _number(geometry.diameterCm),
    'bottom': _number(geometry.bottomDiameterCm),
    'top': _number(geometry.topDiameterCm),
  };

  static String _number(double? value) => value == null ? '' : value.toString();
}
