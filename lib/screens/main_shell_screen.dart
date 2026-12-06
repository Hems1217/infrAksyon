import 'dart:async';
import 'package:flutter/material.dart';
import '../core/responsive_layout.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../models/alert_model.dart';
import '../../models/incident_model.dart';
import '../../models/notification_model.dart';
import '../../models/user_model.dart';
import '../../services/incident_service.dart';
import '../../services/socket_service.dart';
import 'auth/pending_approval_screen.dart';
import 'tabs/home_tab.dart';
import 'tabs/map_tab.dart';
import 'tabs/my_report_tab.dart';
import 'tabs/notifications_tab.dart';
import 'tabs/profile_tab.dart';

class MainShellScreen extends StatefulWidget {
  final UserModel initialUser;

  const MainShellScreen({super.key, required this.initialUser});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late UserModel _user;
  int _currentIndex = 0;
  bool _openReportForm = false;

  List<IncidentModel> _myIncidents = [];
  List<IncidentModel> _liveIncidents = [];
  List<AlertModel> _alerts = [];
  List<NotificationModel> _notifications = [];

  final List<StreamSubscription<dynamic>> _subs = [];

  @override
  void initState() {
    super.initState();
    _user = widget.initialUser;
    _loadAllData();
    _setupSocketListeners();
  }

  Future<void> _loadAllData() async {
    try {
      final results = await Future.wait([
        IncidentService.instance.fetchMyIncidents(),
        IncidentService.instance.fetchLiveIncidents(),
        IncidentService.instance.fetchAlerts(),
        IncidentService.instance.fetchNotifications(),
      ]);
      if (!mounted) return;
      setState(() {
        _myIncidents = results[0] as List<IncidentModel>;
        _liveIncidents = results[1] as List<IncidentModel>;
        _alerts = results[2] as List<AlertModel>;
        _notifications = results[3] as List<NotificationModel>;
      });
    } catch (_) {
      // Keep existing state if a transient refresh fails
    }
  }

  Future<void> _setupSocketListeners() async {
    await SocketService.instance.connect();

    _subs.add(
      SocketService.instance.onUserUpdated.listen((updated) {
        if (!mounted) return;
        setState(() => _user = updated);
        if (!updated.isApproved) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => PendingApprovalScreen(initialUser: updated),
            ),
          );
        }
      }),
    );

    _subs.add(
      SocketService.instance.onIncidentNew.listen((incident) {
        if (!mounted) return;
        setState(() {
          if (incident.reporterUid == _user.id &&
              !_myIncidents.any((e) => e.id == incident.id)) {
            _myIncidents = [incident, ..._myIncidents];
          }
          if ((incident.status == 'verified' ||
                  incident.status == 'resolved') &&
              !_liveIncidents.any((e) => e.id == incident.id)) {
            _liveIncidents = [incident, ..._liveIncidents];
          }
        });
      }),
    );

    _subs.add(
      SocketService.instance.onIncidentUpdated.listen((incident) {
        if (!mounted) return;
        setState(() {
          _myIncidents = _upsertIncident(_myIncidents, incident, onlyMine: true);
          if (incident.status == 'verified' || incident.status == 'resolved') {
            _liveIncidents =
                _upsertIncident(_liveIncidents, incident, onlyMine: false);
          } else {
            _liveIncidents =
                _liveIncidents.where((e) => e.id != incident.id).toList();
          }
        });
      }),
    );

    _subs.add(
      SocketService.instance.onAlertNew.listen((alert) {
        if (!mounted) return;
        setState(() {
          if (!_alerts.any((e) => e.id == alert.id)) {
            _alerts = [alert, ..._alerts];
          }
        });
      }),
    );

    _subs.add(
      SocketService.instance.onNotificationNew.listen((notif) {
        if (!mounted) return;
        setState(() {
          if (!_notifications.any((e) => e.id == notif.id)) {
            _notifications = [notif, ..._notifications];
          }
        });
      }),
    );
  }

  List<IncidentModel> _upsertIncident(
    List<IncidentModel> source,
    IncidentModel item, {
    required bool onlyMine,
  }) {
    if (onlyMine && item.reporterUid != _user.id) return source;
    final idx = source.indexWhere((e) => e.id == item.id);
    if (idx == -1) return [item, ...source];
    final next = [...source];
    next[idx] = item;
    return next;
  }

  Future<void> _markNotificationRead(NotificationModel item) async {
    if (item.isRead) return;
    setState(() {
      _notifications = _notifications
          .map((n) => n.id == item.id ? n.copyWith(isRead: true) : n)
          .toList();
    });
    try {
      await IncidentService.instance.markNotificationRead(item.id);
    } catch (_) {}
  }

  Future<void> _markAllNotificationsRead() async {
    setState(() {
      _notifications =
          _notifications.map((n) => n.copyWith(isRead: true)).toList();
    });
    try {
      await IncidentService.instance.markAllNotificationsRead();
    } catch (_) {}
  }

  void _openCreateReport() {
    setState(() {
      _openReportForm = true;
      _currentIndex = 2;
    });
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications.where((n) => !n.isRead).length;
    final formFactor = ResponsiveLayout.of(context);

    final navItems = [
      const SidebarNavItem(
        label: 'Dashboard',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      const SidebarNavItem(
        label: 'Live Map',
        icon: Icons.map_outlined,
        selectedIcon: Icons.map_rounded,
      ),
      const SidebarNavItem(
        label: 'My Report',
        icon: Icons.assignment_outlined,
        selectedIcon: Icons.assignment_rounded,
      ),
      SidebarNavItem(
        label: 'Notification',
        icon: Icons.notifications_outlined,
        selectedIcon: Icons.notifications_rounded,
        badgeCount: unreadCount,
      ),
      const SidebarNavItem(
        label: 'Profile',
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
      ),
    ];

    final bodyContent = IndexedStack(
      index: _currentIndex,
      children: [
        HomeTab(
          user: _user,
          myIncidents: _myIncidents,
          liveIncidents: _liveIncidents,
          alerts: _alerts,
          notifications: _notifications,
          unreadCount: unreadCount,
          onRefresh: _loadAllData,
          onReportTap: _openCreateReport,
          onOpenMyReports: () => setState(() => _currentIndex = 2),
          onOpenNotifications: () => setState(() => _currentIndex = 3),
          onOpenMap: () => setState(() => _currentIndex = 1),
          onOpenProfile: () => setState(() => _currentIndex = 4),
        ),
        MapTab(
          liveIncidents: _liveIncidents,
          onReportIssueTap: _openCreateReport,
          onIncidentCreated: (incident) {
            setState(() {
              if (!_myIncidents.any((e) => e.id == incident.id)) {
                _myIncidents = [incident, ..._myIncidents];
              }
            });
          },
        ),
        MyReportTab(
          myIncidents: _myIncidents,
          openCreateForm: _openReportForm,
          onConsumeCreateFlag: () {
            if (_openReportForm) {
              setState(() => _openReportForm = false);
            }
          },
          onRefresh: _loadAllData,
          onIncidentCreated: (incident) {
            setState(() {
              if (!_myIncidents.any((e) => e.id == incident.id)) {
                _myIncidents = [incident, ..._myIncidents];
              }
            });
          },
        ),
        NotificationsTab(
          notifications: _notifications,
          alerts: _alerts,
          onRefresh: _loadAllData,
          onTapNotification: _markNotificationRead,
          onMarkAllRead: _markAllNotificationsRead,
        ),
        ProfileTab(user: _user),
      ],
    );

    if (formFactor == DeviceFormFactor.laptop) {
      return Scaffold(
        body: Row(
          children: [
            AppSidebar(
              selectedIndex: _currentIndex,
              onSelect: (idx) => setState(() => _currentIndex = idx),
              items: navItems,
            ),
            Expanded(child: bodyContent),
          ],
        ),
      );
    }

    if (formFactor == DeviceFormFactor.tablet) {
      return Scaffold(
        body: Row(
          children: [
            AppNavigationRail(
              selectedIndex: _currentIndex,
              onSelect: (idx) => setState(() => _currentIndex = idx),
              items: navItems,
            ),
            Expanded(child: bodyContent),
          ],
        ),
      );
    }

    return Scaffold(
      body: bodyContent,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded),
              label: 'Map',
            ),
            const NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment_rounded),
              label: 'My Report',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                backgroundColor: AppColors.primaryOrange,
                label: Text('$unreadCount'),
                child: const Icon(Icons.notifications_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: unreadCount > 0,
                backgroundColor: AppColors.primaryOrange,
                label: Text('$unreadCount'),
                child: const Icon(Icons.notifications_rounded),
              ),
              label: 'Notification',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
