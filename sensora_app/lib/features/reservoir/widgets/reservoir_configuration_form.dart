import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/reservoir/reservoir_math.dart';

/// Formulario visual do reservatorio. Estado e persistencia pertencem a pagina.
class ReservoirConfigurationForm extends StatelessWidget {
  const ReservoirConfigurationForm({
    super.key,
    required this.formKey,
    required this.fields,
    required this.shape,
    required this.coneTipUp,
    required this.saving,
    required this.hasGeometry,
    required this.onShapeChanged,
    required this.onConeTipUpChanged,
    required this.onSave,
    required this.onCancel,
  });

  final GlobalKey<FormState> formKey;
  final Map<String, TextEditingController> fields;
  final ReservoirShape shape;
  final bool coneTipUp;
  final bool saving;
  final bool hasGeometry;
  final ValueChanged<ReservoirShape> onShapeChanged;
  final ValueChanged<bool> onConeTipUpChanged;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Formato do reservatório',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ReservoirShape>(
            initialValue: shape,
            decoration: const InputDecoration(
              labelText: 'Formato',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: ReservoirShape.rectangular,
                child: Text('Retangular'),
              ),
              DropdownMenuItem(
                value: ReservoirShape.verticalCylinder,
                child: Text('Cilíndrico vertical'),
              ),
              DropdownMenuItem(
                value: ReservoirShape.cone,
                child: Text('Cônico vertical'),
              ),
              DropdownMenuItem(
                value: ReservoirShape.truncatedCone,
                child: Text('Tronco de cone vertical'),
              ),
            ],
            onChanged: (value) {
              if (value != null) onShapeChanged(value);
            },
          ),
          const SizedBox(height: 12),
          _dimension('height', 'Altura interna (cm)'),
          const SizedBox(height: 12),
          _dimension('sensor', 'Distância da face do sensor até o fundo (cm)'),
          const SizedBox(height: 12),
          if (shape == ReservoirShape.rectangular) ...[
            _dimension('width', 'Largura interna (cm)'),
            const SizedBox(height: 12),
            _dimension('length', 'Comprimento interno (cm)'),
          ],
          if (shape == ReservoirShape.verticalCylinder ||
              shape == ReservoirShape.cone)
            _dimension('diameter', 'Diâmetro interno (cm)'),
          if (shape == ReservoirShape.cone)
            SwitchListTile(
              title: const Text('Ponta do cone para cima'),
              subtitle: const Text('Desativado = ponta para baixo'),
              value: coneTipUp,
              onChanged: onConeTipUpChanged,
            ),
          if (shape == ReservoirShape.truncatedCone) ...[
            _dimension('bottom', 'Diâmetro interno da base (cm)'),
            const SizedBox(height: 12),
            _dimension('top', 'Diâmetro interno do topo (cm)'),
          ],
          const SizedBox(height: 12),
          const Text(
            'Informe medidas internas. Para caixas com degraus ou geometria '
            'irregular, o volume será apenas uma aproximação.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: saving ? null : onSave,
            icon: saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: const Text('Salvar configuração'),
          ),
          if (hasGeometry)
            TextButton(
              onPressed: onCancel,
              child: const Text('Cancelar'),
            ),
        ],
      ),
    );
  }

  Widget _dimension(String key, String label) => TextFormField(
    controller: fields[key],
    textInputAction: TextInputAction.next,
    scrollPadding: EdgeInsets.zero,
    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    validator: (value) {
      final number = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
      if (number == null || !number.isFinite || number <= 0) {
        return 'Informe uma medida maior que zero';
      }
      return null;
    },
  );
}
