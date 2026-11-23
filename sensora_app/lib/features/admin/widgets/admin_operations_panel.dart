import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/supabase/admin_operations_repository.dart';
import '../../../core/supabase/sensor_lifecycle_repository.dart';
import 'confirm_archive_sensor_dialog.dart';
import 'device_configuration_dialog.dart';

/// Complementa o painel de acessos existente sem alterar grants/RLS atuais.
/// EMQX Serverless: criacao de usuario e ACLs continuam no painel do broker.
class AdminOperationsPanel extends StatefulWidget {
  const AdminOperationsPanel({
    super.key,
    required this.selectedDeviceId,
    required this.selectedDeviceName,
    required this.onCatalogChanged,
  });

  final String? selectedDeviceId;
  final String? selectedDeviceName;
  final Future<void> Function() onCatalogChanged;

  @override
  State<AdminOperationsPanel> createState() => _AdminOperationsPanelState();
}

class _AdminOperationsPanelState extends State<AdminOperationsPanel> {
  final _repo = AdminOperationsRepository();
  final _sensorLifecycle = SensorLifecycleRepository();
  final _email = TextEditingController();
  final _search = TextEditingController();
  final _mqttHost = TextEditingController();
  final _mqttPort = TextEditingController(text: '8883');
  final _mqttUser = TextEditingController();
  final _mqttPassword = TextEditingController();
  final _room = TextEditingController();
  final _slug = TextEditingController();
  final _name = TextEditingController();
  final _prefix = TextEditingController();
  final _sensorType = TextEditingController();
  final _sensorName = TextEditingController();
  final _sensorUnit = TextEditingController();
  final _sensorSuffix = TextEditingController(text: 'telemetria');
  final _sensorKey = TextEditingController();

  List<ManagedAccount> _users = const [];
  List<ManagedSensor> _sensors = const [];
  bool _sensorArchiveSupported = false;
  Map<String, String> _sensorTypesById = const {};
  ManagedAccount? _selectedUser;
  bool _busy = false;
  bool _emqxCreated = false;
  String? _status;
  String? _error;
  List<String> _manualTopics = const [];
  List<String> _previousTopics = const [];

  @override
  void initState() {
    super.initState();
    _reloadSensors();
  }

  @override
  void didUpdateWidget(covariant AdminOperationsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDeviceId != widget.selectedDeviceId) {
      _reloadSensors();
    }
  }

  @override
  void dispose() {
    for (final c in [
      _email, _search, _mqttHost, _mqttPort, _mqttUser, _mqttPassword,
      _room, _slug, _name, _prefix, _sensorType, _sensorName,
      _sensorUnit, _sensorSuffix, _sensorKey,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _perform(
    Future<Map<String, dynamic>> Function() operation, {
    required String success,
    bool reloadCatalog = false,
  }) async {
    if (_busy) return;
    setState(() { _busy = true; _status = null; _error = null; _manualTopics = const []; _previousTopics = const []; });
    try {
      final result = await operation();
      if (!mounted) return;
      final rawTopics = result['live_topics'];
      setState(() {
        _status = success;
        _manualTopics = rawTopics is List
            ? rawTopics.map((t) => t.toString()).toList() : const [];
      });
      if (reloadCatalog) await widget.onCatalogChanged();
      if (widget.selectedDeviceId != null) await _reloadSensors();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _searchUsers() async {
    if (_busy) return;
    final term = _search.text.trim();
    if (term.length < 2) {
      setState(() => _error = 'Digite pelo menos 2 caracteres para buscar.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final users = await _repo.searchUsers(term);
      if (mounted) setState(() { _users = users; _selectedUser = null; });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reloadSensors() async {
    final id = widget.selectedDeviceId;
    if (id == null) {
      if (mounted) {
        setState(() {
          _sensors = const [];
          _sensorArchiveSupported = false;
          _sensorTypesById = const {};
        });
      }
      return;
    }
    try {
      // RPC filtra sensores arquivados no servidor. A Edge Function antiga
      // lista todos, inclusive os removidos; por isso ela nao basta aqui.
      final managed = await _sensorLifecycle.listManageable(id);
      final sensors = managed
          .map((s) => ManagedSensor.fromMap(s.toAdminMap()))
          .toList();
      if (mounted && widget.selectedDeviceId == id) {
        setState(() {
          _sensors = sensors;
          _sensorArchiveSupported = true;
          _sensorTypesById = {for (final s in managed) s.id: s.sensorType};
        });
      }
    } catch (_) {
      // Compatibilidade: enquanto o SQL da etapa 4 nao for instalado,
      // manter o gerenciamento anterior, mas sem oferecer remocao.
      try {
        final sensors = await _repo.sensors(id);
        if (mounted && widget.selectedDeviceId == id) {
          setState(() {
            _sensors = sensors;
            _sensorArchiveSupported = false;
            _sensorTypesById = const {};
          });
        }
      } catch (_) {
        if (mounted && widget.selectedDeviceId == id) {
          setState(() {
            _sensors = const [];
            _sensorArchiveSupported = false;
            _sensorTypesById = const {};
          });
        }
      }
    }
  }

  Future<void> _archiveSensor(ManagedSensor sensor) async {
    final id = widget.selectedDeviceId;
    if (_busy || !_sensorArchiveSupported || id == null) return;
    final sensorType = _sensorTypesById[sensor.id];
    if (sensorType == null || sensorType.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ConfirmArchiveSensorDialog(
        sensorName: sensor.name,
        sensorType: sensorType,
        deviceName: widget.selectedDeviceName ?? 'ESP32',
      ),
    ) ?? false;
    if (!confirmed || !mounted || widget.selectedDeviceId != id) return;
    await _perform(
      () => _sensorLifecycle.archive(
        deviceId: id,
        sensorId: sensor.id,
        expectedSensorType: sensorType,
      ),
      success: 'Sensor removido do catalogo; historico preservado. '
          'Revise publicacoes e ACLs no EMQX.',
      reloadCatalog: true,
    );
  }

  Map<String, dynamic>? _sensorDraft() {
    final type = _sensorType.text.trim();
    final name = _sensorName.text.trim();
    final suffix = _sensorSuffix.text.trim();
    final key = _sensorKey.text.trim();
    if (type.isEmpty || name.isEmpty || suffix.isEmpty || key.isEmpty) {
      setState(() => _error = 'Preencha tipo, nome, sufixo e chave JSON do sensor.');
      return null;
    }
    return {
      'sensor_type': type,
      'display_name': name,
      'unit': _sensorUnit.text.trim(),
      'topic_suffix': suffix,
      'telemetry_key': key,
      'icon_key': type, // ícone automático conforme tipo, sem alterar o banco existente
      'decimals': 1,
      'sort_order': 10,
    };
  }

  Future<void> _deleteAccount() async {
    final account = _selectedUser;
    if (account == null) return;
    var revoked = false;
    String typed = '';
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Excluir conta permanentemente?'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Conta: ${account.email}\n\nDispositivos e leituras persistidos serão preservados. '
                  'Revogue PRIMEIRO o usuário e suas ACLs no EMQX Serverless. '
                  'Esta operação não pode ser desfeita.'),
              CheckboxListTile(
                value: revoked,
                onChanged: (v) => setDialogState(() => revoked = v ?? false),
                contentPadding: EdgeInsets.zero,
                title: const Text('Já revoguei o usuário e as ACLs no EMQX.'),
              ),
              TextField(
                decoration: const InputDecoration(labelText: 'Digite EXCLUIR_CONTA'),
                onChanged: (v) => setDialogState(() => typed = v.trim()),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: revoked && typed == 'EXCLUIR_CONTA'
                  ? () => Navigator.pop(dialog, true) : null,
              child: const Text('Excluir conta'),
            ),
          ],
        ),
      ),
    ) ?? false;
    if (!approved || !mounted) return;
    await _perform(
      () => _repo.deleteUserAfterManualRevocation(account.id),
      success: 'Conta excluída do Supabase. Dispositivos e históricos preservados.',
      reloadCatalog: true,
    );
    if (_error == null && mounted) setState(() { _selectedUser = null; _users = const []; });
  }

  Future<void> _editSelectedDevice() async {
    final deviceId = widget.selectedDeviceId;
    if (deviceId == null || _busy) return;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => DeviceConfigurationDialog(
        repository: _repo,
        deviceId: deviceId,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _status = 'Configuração salva. Ajuste o firmware e as ACLs do EMQX '
          'se os tópicos foram alterados. O histórico foi preservado.';
      _manualTopics = (result['new_topics'] as List?)
              ?.map((topic) => topic.toString()).toList() ?? const [];
      _previousTopics = (result['old_topics'] as List?)
              ?.map((topic) => topic.toString()).toList() ?? const [];
    });
    try {
      await widget.onCatalogChanged();
      if (widget.selectedDeviceId == deviceId) await _reloadSensors();
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            'Configuração salva no Supabase, mas a atualização do catálogo '
            'falhou. Reabra o app e confira: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeDevice(bool active) async {
    final id = widget.selectedDeviceId;
    if (id == null) return;
    var acknowledged = false;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(active ? 'Ativar dispositivo?' : 'Desativar dispositivo?'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(active
                ? 'Confirme que a conta do ESP32 e as ACLs de publicação já estão corretas no EMQX.'
                : 'O Senulora deixará de listar este dispositivo como ativo. '
                    'Desative a publicação no EMQX manualmente; o histórico será mantido.'),
            if (active) CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: acknowledged,
              onChanged: (v) => update(() => acknowledged = v ?? false),
              title: const Text('Verifiquei a configuração no EMQX.'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: !active || acknowledged ? () => Navigator.pop(dialog, true) : null,
              child: Text(active ? 'Ativar' : 'Desativar'),
            ),
          ],
        ),
      ),
    ) ?? false;
    if (!confirm || !mounted) return;
    await _perform(() => _repo.setDeviceActive(id, active),
      success: active ? 'Dispositivo ativado.' : 'Dispositivo desativado; histórico preservado.',
      reloadCatalog: true);
  }

  Widget _field(String label, TextEditingController c, {bool secret = false}) =>
      Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(
        controller: c, obscureText: secret,
        decoration: InputDecoration(labelText: label, isDense: true),
      ));

  @override
  Widget build(BuildContext context) {
    final account = _selectedUser;
    final device = widget.selectedDeviceId;
    return Card(
      child: Padding(padding: const EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Cadastros e operações',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          const Text('Supabase pelo Senulora; autenticação e ACLs MQTT no EMQX '
              'Serverless continuam manuais.', style: TextStyle(fontSize: 12)),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
          if (_status != null) Text(_status!, style: const TextStyle(color: Colors.green)),
          if (_previousTopics.isNotEmpty &&
              _previousTopics.join('|') != _manualTopics.join('|')) ...[
            const SizedBox(height: 6),
            const Text('Tópicos anteriores (referência para migração):'),
            SelectableText(_previousTopics.join('\n')),
          ],
          if (_manualTopics.isNotEmpty) ...[
            const SizedBox(height: 6),
            const Text('Confira as ACLs no EMQX para estes tópicos:'),
            SelectableText(_manualTopics.join('\n')),
            TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: _manualTopics.join('\n'))),
              icon: const Icon(Icons.copy), label: const Text('Copiar tópicos'),
            ),
          ],
          ExpansionTile(
            title: const Text('1. Usuários: convite, busca e exclusão'),
            children: [
              _field('E-mail para convite', _email),
              FilledButton.tonal(
                onPressed: _busy ? null : () => _perform(
                  () => _repo.inviteUser(_email.text),
                  success: 'Convite solicitado. Verifique a entrega do e-mail e configure o EMQX manualmente.'),
                child: const Text('Convidar usuário'),
              ),
              const SizedBox(height: 8),
              _field('Pesquisar conta por e-mail / UUID', _search),
              OutlinedButton.icon(onPressed: _busy ? null : _searchUsers,
                icon: const Icon(Icons.search),label: const Text('Pesquisar usuários')),
              for (final user in _users)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  selected: account?.id == user.id,
                  title: Text(user.email.isEmpty ? user.id : user.email),
                  subtitle: Text('MQTT: ${user.mqttUsername.isEmpty ? "não vinculado" : user.mqttUsername}'),
                  leading: Icon(account?.id == user.id
                      ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                  onTap: () => setState(() => _selectedUser = user),
                ),
              if (account != null) ...[
                SelectableText('Usuário selecionado: ${account.id}',
                    style: const TextStyle(fontSize: 11)),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _deleteAccount,
                  icon: const Icon(Icons.person_remove_outlined),
                  label: const Text('Excluir conta (com confirmação)'),
                ),
              ],
            ],
          ),
          ExpansionTile(
            title: const Text('2. Vincular credencial MQTT já criada no EMQX'),
            children: [
              Text('Conta selecionada: ${account?.email ?? "selecione acima"}'),
              _field('Host MQTT (sem https://)', _mqttHost),
              _field('Porta TLS', _mqttPort),
              _field('Usuário MQTT existente no EMQX', _mqttUser),
              _field('Senha MQTT existente no EMQX', _mqttPassword, secret: true),
              const Text('O Senulora criptografa a senha no Supabase. '
                  'Esta operação NÃO cria o usuário no broker.',
                  style: TextStyle(fontSize: 12)),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _emqxCreated,
                onChanged: _busy ? null : (v) => setState(() => _emqxCreated = v ?? false),
                title: const Text('Já criei a autenticação MQTT dessa pessoa no EMQX.'),
              ),
              FilledButton.tonal(
                onPressed: _busy || account == null || !_emqxCreated ? null : () => _perform(
                  () => _repo.bindMqtt(
                    userId: account.id,
                    host: _mqttHost.text,
                    port: int.tryParse(_mqttPort.text) ?? 0,
                    username: _mqttUser.text,
                    password: _mqttPassword.text,
                  ),
                  success: 'Credencial vinculada. Verifique ALLOW Subscribe no EMQX.'
                ).whenComplete(() { if (mounted) { _mqttPassword.clear(); setState(() => _emqxCreated = false); } }),
                child: const Text('Vincular credencial'),
              ),
            ],
          ),
          ExpansionTile(
            title: const Text('3. Registrar ESP32 e sensores'),
            children: [
              Text('Manager inicial: ${account?.email ?? "selecione usuário na seção 1"}'),
              _field('Ambiente (ex.: Horta das Flores)', _room),
              _field('Identificador do ambiente (ex.: horta-das-flores)', _slug),
              _field('Nome do ESP32', _name),
              _field('Prefixo MQTT (ex.: horta-das-flores/sensor-ultrason)', _prefix),
              const Divider(),
              const Text('Sensor inicial (outros sensores podem ser adicionados depois)'),
              _field('Tipo (ex.: distance, temperature, humidity)', _sensorType),
              _field('Nome visível', _sensorName),
              _field('Unidade (ex.: cm, °C, %)', _sensorUnit),
              _field('Sufixo do tópico (ex.: telemetria)', _sensorSuffix),
              _field('Chave do JSON (ex.: distance)', _sensorKey),
              FilledButton.tonal(
                onPressed: _busy || account == null ? null : () {
                  final sensor = _sensorDraft();
                  if (sensor == null) return;
                  _perform(
                    () => _repo.registerDevice(
                      initialUserId: account.id, roomName: _room.text,
                      roomSlug: _slug.text, deviceName: _name.text,
                      mqttPrefix: _prefix.text, sensors: [sensor],
                    ),
                    success: 'ESP32 cadastrado INATIVO. Configure a conta e ALLOW Publish '
                      'manualmente no EMQX; depois selecione e ative o dispositivo.',
                    reloadCatalog: true,
                  );
                },
                child: const Text('Registrar ESP32 (inativo)'),
              ),
              if (device != null) ...[
                const Divider(),
                Text('Dispositivo selecionado: ${widget.selectedDeviceName ?? device}'),
                OutlinedButton(
                  onPressed: _busy ? null : () {
                    final sensor = _sensorDraft();
                    if (sensor == null) return;
                    _perform(() => _repo.addSensors(device, [sensor]),
                      success: 'Sensor adicionado. Verifique a ACL correspondente no EMQX.',
                      reloadCatalog: true);
                  },
                  child: const Text('Adicionar sensor ao dispositivo selecionado'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _editSelectedDevice,
                  icon: const Icon(Icons.tune_outlined),
                  label: const Text('Configurar ESP32 selecionada'),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  OutlinedButton(onPressed: _busy ? null : () => _changeDevice(true),
                    child: const Text('Ativar dispositivo')),
                  OutlinedButton(onPressed: _busy ? null : () => _changeDevice(false),
                    child: const Text('Desativar dispositivo')),
                ]),
                for (final sensor in _sensors)
                  ListTile(
                    dense: true,
                    title: Text(sensor.name),
                    subtitle: Text('Tópico: ${sensor.topicSuffix}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: sensor.active,
                          onChanged: _busy ? null : (v) => _perform(
                            () => _repo.setSensorActive(sensor.id, v),
                            success: v
                                ? 'Sensor ativado.'
                                : 'Sensor desativado sem apagar histórico.',
                            reloadCatalog: true,
                          ),
                        ),
                        if (_sensorArchiveSupported)
                          PopupMenuButton<String>(
                            tooltip: 'Opções do sensor',
                            enabled: !_busy,
                            icon: const Icon(Icons.more_vert),
                            itemBuilder: (context) => const [
                              PopupMenuItem<String>(
                                value: 'archive',
                                child: Text('Remover sensor'),
                              ),
                            ],
                            onSelected: (choice) {
                              if (choice == 'archive') _archiveSensor(sensor);
                            },
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ],
      )),
    );
  }
}
