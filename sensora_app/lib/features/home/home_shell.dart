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

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  late final PlatformAccessRepository _accessRepository;
  bool _isPlatformAdmin = false;

  @override
  void initState() {
    super.initState();
    widget.mqttService.connect();
    _accessRepository = PlatformAccessRepository();
    _loadAdminStatus();
  }

  Future<void> _loadAdminStatus() async {
    final allowed = await _accessRepository.isPlatformAdmin();
    if (mounted) setState(() => _isPlatformAdmin = allowed);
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
      const DeviceRolesPage(),
      if (_isPlatformAdmin) AdminAccessPage(repository: _accessRepository),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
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
