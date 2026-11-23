import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/models/sensor_definition.dart';
import '../../core/reservoir/reservoir_math.dart';
import '../../core/supabase/reservoir_repository.dart';
import 'controllers/reservoir_readings_controller.dart';
import 'models/reservoir_form_mapper.dart';
import 'models/reservoir_readings_preview.dart';
import 'widgets/reservoir_configuration_form.dart';
import 'widgets/reservoir_readings_preview_card.dart';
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
  ReservoirReadingsPreview? _preview;
  bool _previewLoading = false;
  String? _previewError;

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

  /// Atualiza o estado visual imediatamente, sem mudar o contrato de
  /// notificacoes do controller usado pelos testes e fluxos legados.
  Future<void> _calculateLevel() async {
    final operation = _readings.refresh();
    if (mounted) setState(() {});
    await operation;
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
      if (geometry != null) {
        _fill(geometry);
        _refreshPreview();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar o reservatório: $e';
      });
    }
  }

  /// Consulta apenas os horários ao abrir e ao tocar em atualizar.
  /// Não calcula litros e não inicia temporizador/polling.
  Future<void> _refreshPreview() async {
    if (!mounted || _previewLoading) return;
    setState(() {
      _previewLoading = true;
      _previewError = null;
      _preview = null;
    });
    try {
      final dates = await _repository.getRecentDistanceTimestamps(
        widget.sensor.deviceId,
      );
      if (!mounted) return;
      setState(() {
        _preview = ReservoirReadingsPreview.fromTimestamps(
          dates,
          checkedAt: DateTime.now().toUtc(),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _previewError = 'Falha ao consultar as datas.');
    } finally {
      if (mounted) setState(() => _previewLoading = false);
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
      _readings.clear();
      _refreshPreview();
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
    // Detalhes de excecoes ficam no controller para diagnostico; o usuario
    // recebe uma explicacao simples sem expor resposta HTTP ou stack trace.
    final error = _error ?? (_readings.error == null
        ? null
        : 'Não foi possível consultar as leituras do reservatório. '
          'Confira sua conexão e tente novamente.');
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
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.schedule_outlined,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Para uma média com 10 medições atuais, mantenha a '
                          'ESP32 ligada e transmitindo por cerca de 10 minutos '
                          'antes de calcular.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ReservoirReadingsPreviewCard(
                    preview: _preview,
                    loading: _previewLoading,
                    error: _previewError,
                    onRefresh: _refreshPreview,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _readings.isLoading ? null : _calculateLevel,
                    icon: _readings.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.calculate_outlined),
                    label: Text(_readings.isLoading
                        ? 'Calculando nível...'
                        : 'Calcular nível do reservatório'),
                  ),
                  const SizedBox(height: 12),
                  ReservoirSummaryCard(
                    estimate: estimate,
                    data: window,
                    hasRequested: _readings.hasRequested && error == null,
                    loading: _readings.isLoading,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'O cálculo usa as 10 últimas medições de distância '
                    'registradas no Supabase, independentemente do intervalo '
                    'entre elas. Nenhuma medição nova é solicitada à ESP32.',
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
