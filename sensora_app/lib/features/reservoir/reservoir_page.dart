import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/models/sensor_definition.dart';
import '../../core/reservoir/reservoir_math.dart';
import '../../core/supabase/reservoir_repository.dart';
import 'controllers/reservoir_readings_controller.dart';
import 'models/reservoir_form_mapper.dart';
import 'widgets/reservoir_configuration_form.dart';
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

  late final ReservoirReadingsController _readings;
  ReservoirGeometry? _geometry;
  ReservoirShape _shape = ReservoirShape.rectangular;
  bool _coneTipUp = false;
  bool _loading = true;
  bool _saving = false;
  bool _canManage = false;
  bool _showForm = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _readings = ReservoirReadingsController(
      deviceId: widget.sensor.deviceId,
      loadDistances: _repository.getRecentDistances,
      geometry: () => _geometry,
    )..addListener(_onReadingsChanged);
    _initialize();
  }

  void _onReadingsChanged() {
    if (mounted) setState(() {});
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
      await _readings.refresh();
      if (!mounted) return;
      _readings.start();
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
    final values = ReservoirFormMapper.toFields(geo);
    for (final entry in values.entries) {
      _fields[entry.key]!.text = entry.value;
    }
  }

  ReservoirGeometry _formGeometry() => ReservoirFormMapper.fromFields(
    shape: _shape,
    coneTipUp: _coneTipUp,
    values: _fields.map((name, field) => MapEntry(name, field.text)),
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
      await _readings.refresh();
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
    _readings.removeListener(_onReadingsChanged);
    _readings.dispose();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final geo = _geometry;
    final window = _readings.window;
    final error = _error ?? _readings.error;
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
            onPressed: _readings.refresh,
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
                if (error != null) ...[
                  _message(error, Icons.wifi_off_outlined),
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
                  if (_showForm)
                    ReservoirConfigurationForm(
                      formKey: _formKey,
                      fields: _fields,
                      shape: _shape,
                      coneTipUp: _coneTipUp,
                      saving: _saving,
                      hasGeometry: _geometry != null,
                      onShapeChanged: (value) => setState(() => _shape = value),
                      onConeTipUpChanged: (value) =>
                          setState(() => _coneTipUp = value),
                      onSave: _save,
                      onCancel: () => setState(() => _showForm = false),
                    ),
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
}
