import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/mqtt/mqtt_service.dart';
import '../../core/supabase/sensor_history_repository.dart';
import '../../core/supabase/platform_access_repository.dart';
import '../admin/admin_access_page.dart';
import '../analytics/analytics_overview_page.dart';
import '../dashboard/dashboard_page.dart';
import '../devices/device_roles_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.mqttService,
    required this.historyRepository,
    required this.userEmail,
    required this.onLogout,
    required this.onDeleteAccount,
  });

  final MqttService mqttService;
  final SensorHistoryRepository historyRepository;
  final String userEmail;
  final Future<void> Function() onLogout;
  final Future<void> Function() onDeleteAccount;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  int _catalogRevision = 0;
  bool _adminCheckBusy = false;
  String? _adminCheckError;
  late final PlatformAccessRepository _accessRepository;
  bool _isPlatformAdmin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.mqttService.connect();
    _accessRepository = PlatformAccessRepository();
    unawaited(_loadAdminStatus());
  }

  Future<void> _loadAdminStatus() async {
    if (_adminCheckBusy) return;
    _adminCheckBusy = true;
    try {
      final allowed = await _accessRepository.verifyPlatformAdmin();
      if (!mounted) return;
      setState(() {
        _isPlatformAdmin = allowed;
        _adminCheckError = null;
        if (!allowed && _index >= 3) _index = 0;
      });
    } catch (error) {
      if (!mounted) return;
      // Preserva o último estado conhecido; a função no servidor continua
      // verificando autorização REAL em todas as operações administrativas.
      if (_isPlatformAdmin) {
        setState(() => _adminCheckError =
            'Não foi possível verificar a administração. Confira a conexão e tente novamente.');
      }
      // Nunca mostrar alerta administrativo a viewers ou durante a
      // primeira verificação de uma conta comum.
      debugPrint('[ADMIN] Verificação temporariamente indisponível: $error');
    } finally {
      _adminCheckBusy = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadAdminStatus());
      unawaited(_tryRefreshCatalog());
    }
  }

  Future<void> _tryRefreshCatalog() async {
    try {
      await widget.mqttService.refreshSensorCatalog();
    } catch (error) {
      debugPrint('[CATALOGO] Atualização indisponível: $error');
    }
  }

  Future<void> _refreshCatalogAfterAdmin() async {
    await widget.mqttService.refreshSensorCatalog();
    if (mounted) setState(() => _catalogRevision++);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(
        mqttService: widget.mqttService,
        historyRepository: widget.historyRepository,
        userEmail: widget.userEmail,
        onLogout: widget.onLogout,
        onDeleteAccount: widget.onDeleteAccount,
      ),
      AnalyticsOverviewPage(
        mqttService: widget.mqttService,
        historyRepository: widget.historyRepository,
      ),
      DeviceRolesPage(
        key: ValueKey<int>(_catalogRevision),
        onCatalogChanged: _refreshCatalogAfterAdmin,
      ),
      if (_isPlatformAdmin)
        AdminAccessPage(
          repository: _accessRepository,
          onCatalogChanged: _refreshCatalogAfterAdmin,
        ),
    ];

    return Scaffold(
      body: Column(
        children: [
          if (_adminCheckError != null)
            MaterialBanner(
              content: Text(_adminCheckError!),
              actions: [
                TextButton(
                  onPressed: _adminCheckBusy ? null : _loadAdminStatus,
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          Expanded(child: IndexedStack(index: _index, children: pages)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) {
          setState(() => _index = value);
          if (value <= 2) unawaited(_tryRefreshCatalog());
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(
              Icons.grid_view_rounded,
              color: AppColors.primary,
            ),
            label: 'Visão geral',
          ),
          const NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: Icon(Icons.show_chart, color: AppColors.primary),
            label: 'Análises',
          ),
          const NavigationDestination(
            icon: Icon(Icons.devices_other_outlined),
            selectedIcon: Icon(Icons.devices_other, color: AppColors.primary),
            label: 'Dispositivos',
          ),
          if (_isPlatformAdmin)
            const NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: Icon(
                Icons.admin_panel_settings,
                color: AppColors.primary,
              ),
              label: 'Admin',
            ),
        ],
      ),
    );
  }
}
