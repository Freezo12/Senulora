import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/models/sensor_definition.dart';
import '../../core/reservoir/reservoir_math.dart';
import '../../core/supabase/reservoir_repository.dart';
import 'widgets/reservoir_summary_card.dart';

class ReservoirPage extends StatefulWidget {
  const ReservoirPage({super.key, required this.sensor});

  final SensorDefinition sensor;

  @override
  State<ReservoirPage> createState() => _ReservoirPageState();
}

class _ReservoirPageState extends State<ReservoirPage> {
  final _repository = ReservoirRepository();
  final _formKey = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{
    'height': TextEditingController(),
    'sensor': TextEditingController(),
    'width': TextEditingController(),
    'length': TextEditingController(),
    'diameter': TextEditingController(),
    'bottom': TextEditingController(),
    'top': TextEditingController(),
  };

  Timer? _timer;
  ReservoirGeometry? _geometry;
  DistanceWindow? _window;
  ReservoirShape _shape = ReservoirShape.rectangular;
  bool _coneTipUp = false;
  bool _loading = true;
  bool _saving = false;
  bool _polling = false;
  bool _canManage = false;
  bool _showForm = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final permissions = await _repository.canManage(widget.sensor.deviceId);
      final geometry = await _repository.getGeometry(widget.sensor.deviceId);
      if (!mounted) return;
      setState(() {
        _canManage = permissions;
        _geometry = geometry;
        _showForm = geometry == null && permissions;
        _loading = false;
      });
      if (geometry != null) _fill(geometry);
      await _poll();
      if (!mounted) return;
      _timer = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar o reservatório: $e';
      });
    }
  }

  void _fill(ReservoirGeometry geo) {
    _shape = geo.shape;
    _coneTipUp = geo.coneTipUp;
    _fields['height']!.text = _number(geo.heightCm);
    _fields['sensor']!.text = _number(geo.sensorToBottomCm);
    _fields['width']!.text = _number(geo.widthCm);
    _fields['length']!.text = _number(geo.lengthCm);
    _fields['diameter']!.text = _number(geo.diameterCm);
    _fields['bottom']!.text = _number(geo.bottomDiameterCm);
    _fields['top']!.text = _number(geo.topDiameterCm);
  }

  static String _number(double? value) => value == null ? '' : value.toString();

  Future<void> _poll() async {
    if (_polling || !mounted) return;
    _polling = true;
    try {
      final readings = await _repository.getRecentDistances(
        widget.sensor.deviceId,
      );
      if (!mounted) return;
      setState(() {
        _window = DistanceAverager.aggregate(
          readings,
          now: DateTime.now().toUtc(),
          geometry: _geometry,
        );
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _window = null;
        _error = 'Não foi possível atualizar as medições: $e';
      });
    } finally {
      _polling = false;
    }
  }

  double? _read(String name) {
    final text = _fields[name]!.text.trim().replaceAll(',', '.');
    return text.isEmpty ? null : double.tryParse(text);
  }

  ReservoirGeometry _formGeometry() => ReservoirGeometry(
    shape: _shape,
    heightCm: _read('height') ?? 0,
    sensorToBottomCm: _read('sensor') ?? 0,
    widthCm: _shape == ReservoirShape.rectangular ? _read('width') : null,
    lengthCm: _shape == ReservoirShape.rectangular ? _read('length') : null,
    diameterCm:
        _shape == ReservoirShape.verticalCylinder ||
            _shape == ReservoirShape.cone
        ? _read('diameter')
        : null,
    bottomDiameterCm: _shape == ReservoirShape.truncatedCone
        ? _read('bottom')
        : null,
    topDiameterCm: _shape == ReservoirShape.truncatedCone ? _read('top') : null,
    coneTipUp: _shape == ReservoirShape.cone && _coneTipUp,
  );

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final geo = _formGeometry();
    if (!geo.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha todas as dimensões positivas.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _repository.saveGeometry(widget.sensor.deviceId, geo);
      if (!mounted) return;
      setState(() {
        _geometry = geo;
        _showForm = false;
        _error = null;
      });
      await _poll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Não foi possível salvar: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final geo = _geometry;
    final window = _window;
    final estimate = geo != null && window?.meanCm != null
        ? geo.estimate(window!.meanCm!)
        : null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Reservatório'),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Atualizar medições',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _poll,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                28 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              children: [
                Text(
                  widget.sensor.deviceName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'O volume é uma estimativa a partir da distância medida e '
                  'das dimensões internas do reservatório.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                if (_error != null) ...[
                  _message(_error!, Icons.wifi_off_outlined),
                  const SizedBox(height: 12),
                ],
                if (geo == null)
                  _message(
                    _canManage
                        ? 'Cadastre o formato e as dimensões abaixo.'
                        : 'O gestor ainda não configurou as dimensões deste reservatório.',
                    Icons.info_outline,
                  )
                else ...[
                  ReservoirSummaryCard(estimate: estimate, data: window),
                  const SizedBox(height: 12),
                  Text(
                    'Distância bruta: leituras individuais registradas no Supabase. '
                    'Média calculada a partir de pelo menos 10 amostras válidas '
                    'nos últimos 15 segundos.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (_canManage) ...[
                  const SizedBox(height: 18),
                  if (!_showForm)
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _showForm = true),
                      icon: const Icon(Icons.tune_rounded),
                      label: const Text('Configurar reservatório'),
                    ),
                  if (_showForm) _configurationForm(),
                ],
              ],
            ),
    );
  }

  Widget _message(String text, IconData icon) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );

  Widget _configurationForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Formato do reservatório',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ReservoirShape>(
            initialValue: _shape,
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
              if (value != null) setState(() => _shape = value);
            },
          ),
          const SizedBox(height: 12),
          _dimension('height', 'Altura interna (cm)'),
          const SizedBox(height: 12),
          _dimension('sensor', 'Distância da face do sensor até o fundo (cm)'),
          const SizedBox(height: 12),
          if (_shape == ReservoirShape.rectangular) ...[
            _dimension('width', 'Largura interna (cm)'),
            const SizedBox(height: 12),
            _dimension('length', 'Comprimento interno (cm)'),
          ],
          if (_shape == ReservoirShape.verticalCylinder ||
              _shape == ReservoirShape.cone)
            _dimension('diameter', 'Diâmetro interno (cm)'),
          if (_shape == ReservoirShape.cone)
            SwitchListTile(
              title: const Text('Ponta do cone para cima'),
              subtitle: const Text('Desativado = ponta para baixo'),
              value: _coneTipUp,
              onChanged: (value) => setState(() => _coneTipUp = value),
            ),
          if (_shape == ReservoirShape.truncatedCone) ...[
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
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: const Text('Salvar configuração'),
          ),
          if (_geometry != null)
            TextButton(
              onPressed: () => setState(() => _showForm = false),
              child: const Text('Cancelar'),
            ),
        ],
      ),
    );
  }

  Widget _dimension(String key, String label) => TextFormField(
    controller: _fields[key],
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
