import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';
import 'package:sensora/features/reservoir/models/reservoir_form_mapper.dart';

void main() {
  test('formulario retangular aceita virgula e preserva volume', () {
    final geometry = ReservoirFormMapper.fromFields(
      shape: ReservoirShape.rectangular,
      coneTipUp: false,
      values: {
        'height': '100,0', 'sensor': '100', 'width': '60',
        'length': '80', 'diameter': '900',
      },
    );
    expect(geometry.isValid, isTrue);
    expect(geometry.estimate(30)!.volumeLiters, closeTo(336, 0.001));
    expect(geometry.diameterCm, isNull);
  });

  test('formulario ignora dimensoes ocultas ao trocar formato', () {
    final geometry = ReservoirFormMapper.fromFields(
      shape: ReservoirShape.verticalCylinder,
      coneTipUp: true,
      values: {'height': '100', 'sensor': '100', 'diameter': '40',
        'width': '90', 'length': '90'},
    );
    expect(geometry.isValid, isTrue);
    expect(geometry.widthCm, isNull);
    expect(geometry.lengthCm, isNull);
    expect(geometry.coneTipUp, isFalse);
  });

  test('formulario mantem orientacao do cone', () {
    final geometry = ReservoirFormMapper.fromFields(
      shape: ReservoirShape.cone,
      coneTipUp: true,
      values: {'height': '100', 'sensor': '100', 'diameter': '40'},
    );
    expect(geometry.isValid, isTrue);
    expect(geometry.coneTipUp, isTrue);
  });

  test('campos vazios permanecem invalidos', () {
    final geometry = ReservoirFormMapper.fromFields(
      shape: ReservoirShape.truncatedCone,
      coneTipUp: false,
      values: {'height': '100', 'sensor': '', 'bottom': '25', 'top': '50'},
    );
    expect(geometry.isValid, isFalse);
  });

  test('preenchimento de geometria existente preserva valores', () {
    const geometry = ReservoirGeometry(
      shape: ReservoirShape.truncatedCone,
      heightCm: 125,
      sensorToBottomCm: 140,
      bottomDiameterCm: 24,
      topDiameterCm: 36,
    );
    final fields = ReservoirFormMapper.toFields(geometry);
    expect(fields['height'], '125.0');
    expect(fields['width'], '');
    final recreated = ReservoirFormMapper.fromFields(
      shape: geometry.shape,
      coneTipUp: geometry.coneTipUp,
      values: fields,
    );
    expect(recreated.bottomDiameterCm, geometry.bottomDiameterCm);
    expect(recreated.topDiameterCm, geometry.topDiameterCm);
    expect(recreated.sensorToBottomCm, geometry.sensorToBottomCm);
  });
}
