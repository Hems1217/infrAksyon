import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infraksyon/core/app_theme.dart';
import 'package:infraksyon/core/brand_widgets.dart';
import 'package:infraksyon/core/road_damage_form_fields.dart';
import 'package:infraksyon/core/roxas_map_config.dart';
import 'package:infraksyon/models/incident_model.dart';
import 'package:infraksyon/models/notification_model.dart';
import 'package:infraksyon/models/user_model.dart';
import 'package:infraksyon/screens/admin/admin_shell_screen.dart';
import 'package:infraksyon/screens/auth/login_screen.dart';
import 'package:infraksyon/screens/auth/register_screen.dart';
import 'package:infraksyon/screens/main_shell_screen.dart';
import 'package:infraksyon/screens/tabs/home_tab.dart';
import 'package:infraksyon/screens/tabs/map_tab.dart';
import 'package:latlong2/latlong.dart';

void expectNoLayoutError(WidgetTester tester) {
  final err = tester.takeException();
  if (err != null) {
    fail(err.toString());
  }
}

void main() {
  test('Model JSON parsing works for UserModel, IncidentModel, NotificationModel', () {
    final user = UserModel.fromJson({
      'id': 'u-1',
      'full_name': 'Juan Dela Cruz',
      'email': 'test@infraksyon.local',
      'phone': '09171234567',
      'barangay': 'Brgy. San Jose',
      'address': '124 Rizal St',
      'id_type': 'PhilSys',
      'status': 'approved',
      'role': 'resident',
    });
    expect(user.firstName, 'Juan');
    expect(user.isApproved, isTrue);

    final incident = IncidentModel.fromJson({
      'id': 'inc-1',
      'reporter_uid': 'u-1',
      'reporter_name': 'Juan Dela Cruz',
      'reporter_barangay': 'Brgy. San Jose',
      'category': 'Damaged Road / Pothole',
      'road_type': 'Concrete Road',
      'damage_type': 'Cracking',
      'distress_type': 'Cracking-Crocodile -Narrow',
      'quantity_measure': 'L: 2.50 m × W: 1.20 m (3.00 sq.m)',
      'description': 'Deep pothole near market',
      'latitude': 11.5858,
      'longitude': 122.7518,
      'status': 'verified',
    });
    expect(incident.shortCategory, 'Cracking');
    expect(incident.roadType, 'Concrete Road');
    expect(incident.distressType, 'Cracking-Crocodile -Narrow');
    expect(RoadDamageCatalog.concreteDefects.length, 5);
    expect(RoadDamageCatalog.asphaltDefects.length, 3);
    expect(RoadDamageCatalog.allDistresses.length, 13);

    final lowCalc = RoadDamageCatalog.evaluate(
      roadType: RoadDamageCatalog.concreteRoad,
      damageType: 'Scaling',
      distressType: 'Scaling-Minor',
      measureValue: 2.0,
    );
    expect(lowCalc.priorityCategory, RoadDamageCatalog.catMonitoring);

    final midCalc = RoadDamageCatalog.evaluate(
      roadType: RoadDamageCatalog.asphaltRoad,
      damageType: 'Cracking',
      distressType: 'Cracking-Crocodile -Narrow',
      measureValue: 9.0,
    );
    expect(midCalc.priorityCategory, RoadDamageCatalog.catFieldInspection);

    final highCalc = RoadDamageCatalog.evaluate(
      roadType: RoadDamageCatalog.asphaltRoad,
      damageType: 'Cracking',
      distressType: 'Cracking- Crocodile-Wide',
      measureValue: 25.0,
    );
    expect(highCalc.priorityCategory, RoadDamageCatalog.catImmediateAction);

    // Roxas, Oriental Mindoro map bounds & clamping check
    expect(RoxasMapConfig.isInsideRoxas(RoxasMapConfig.poblacionCenter), isTrue);
    expect(RoxasMapConfig.isInsideRoxas(const LatLng(14.5995, 120.9842)), isFalse);
    final clamped = RoxasMapConfig.clampToRoxas(const LatLng(14.5995, 120.9842));
    expect(RoxasMapConfig.isInsideRoxas(clamped), isTrue);
    expect(RoxasMapConfig.barangays.length, 20);

    final notif = NotificationModel.fromJson({
      'id': 'n-1',
      'user_uid': 'u-1',
      'title': 'Report Verified',
      'body': 'Your report was verified.',
      'type': 'incident_update',
      'is_read': 0,
    });
    expect(notif.isRead, isFalse);
  });

  testWidgets('LoginScreen shows welcome copy and Register for free opens Terms modal',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const LoginScreen(),
      ),
    );
    await tester.pump();

    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Citizen'), findsNothing);
    expect(find.text('Admin'), findsNothing);
    expect(find.text('test@infraksyon.local'), findsNothing);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Register for free'), findsOneWidget);

    await tester.ensureVisible(find.text('Register for free'));
    await tester.tap(find.text('Register for free'));
    await tester.pumpAndSettle();

    expect(find.text('Terms & Data Privacy'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
    expect(find.text('I Agree & Continue'), findsOneWidget);
  });

  testWidgets('HomeTab renders welcome header, split stat cards, and CTA',
      (WidgetTester tester) async {
    const user = UserModel(
      id: 'u-1',
      fullName: 'Juan Dela Cruz',
      email: 'test@infraksyon.local',
      phone: '09171234567',
      barangay: 'Brgy. San Jose',
      address: '124 Rizal St',
      idType: 'PhilSys',
      status: 'approved',
      role: 'resident',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: HomeTab(
            user: user,
            myIncidents: const [],
            liveIncidents: const [],
            alerts: const [],
            onRefresh: () async {},
            onReportTap: () {},
            onOpenMyReports: () {},
            onOpenNotifications: () {},
            onOpenMap: () {},
            onOpenProfile: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Welcome back,'), findsOneWidget);
    expect(find.text('Juan Dela Cruz!'), findsOneWidget);
    expect(find.text('Total Reports'), findsOneWidget);
    expect(find.text('Quick Access'), findsOneWidget);
    expect(find.text('Active Reports'), findsOneWidget);
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  testWidgets('StatusBadge displays status labels correctly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: const [
              StatusBadge(status: 'pending'),
              StatusBadge(status: 'verified'),
              StatusBadge(status: 'resolved'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Resolved'), findsOneWidget);
  });

  testWidgets('RoxasMapConfig loads major, minor, and street road segments',
      (WidgetTester tester) async {
    final roads = await tester.runAsync(() => RoxasMapConfig.loadRoadNetwork());
    expect(roads, isNotNull);
    expect(roads!, isNotEmpty);
    expect(roads.any((r) => r.tier == 1), isTrue);
    expect(roads.any((r) => r.tier == 2), isTrue);
    expect(roads.any((r) => r.tier == 3), isTrue);

    final hybridLayers = RoxasMapConfig.buildBaseTileLayers(isHybrid: true);
    expect(hybridLayers.first.maxNativeZoom, 20);
    final streetLayers = RoxasMapConfig.buildBaseTileLayers(isHybrid: false);
    expect(streetLayers.first.maxNativeZoom, 19);
  });

  testWidgets('RoadDamageClassificationSection renders synchronized road damage choices',
      (WidgetTester tester) async {
    final lengthCtrl = TextEditingController(text: '2');
    final widthCtrl = TextEditingController(text: '1.5');
    final notesCtrl = TextEditingController();
    addTearDown(() {
      lengthCtrl.dispose();
      widthCtrl.dispose();
      notesCtrl.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: RoadDamageClassificationSection(
              selectedRoadType: RoadDamageCatalog.concreteRoad,
              selectedDamageType: RoadDamageCatalog.defectsForRoadType(
                RoadDamageCatalog.concreteRoad,
              ).first,
              selectedDistressType: RoadDamageCatalog.recommendedDistressesFor(
                RoadDamageCatalog.defectsForRoadType(
                  RoadDamageCatalog.concreteRoad,
                ).first,
                roadType: RoadDamageCatalog.concreteRoad,
              ).first,
              showAllDistresses: false,
              lengthCtrl: lengthCtrl,
              widthCtrl: widthCtrl,
              notesCtrl: notesCtrl,
              computedQuantitySummary:
                  formatQuantitySummary(lengthCtrl.text, widthCtrl.text),
              onRoadTypeChanged: (_) {},
              onDamageTypeChanged: (_) {},
              onDistressTypeChanged: (_) {},
              onToggleShowAllDistresses: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1. Select Kind of Road'), findsOneWidget);
    expect(find.text(RoadDamageCatalog.concreteRoad), findsOneWidget);
    expect(find.text(RoadDamageCatalog.asphaltRoad), findsOneWidget);
    expect(find.text('2. ${RoadDamageCatalog.concreteRoad} Damage Type'),
        findsOneWidget);
    expect(find.text('3. Select Distress Classification'), findsOneWidget);
    expect(find.text('4. Quantity (Measure of Distress)'), findsOneWidget);
    expect(computeNumericMeasure('2', '1.5'), 3.0);
    expect(formatQuantitySummary('2', '1.5'),
        'L: 2.00 m × W: 1.50 m (3.00 sq.m)');
  });

  testWidgets('MapTab handles desktop viewport rebuilds and 3D toggle without cameraConstraint assertion',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MapTab(
          liveIncidents: const [],
          onReportIssueTap: () {},
        ),
      ),
    );
    await tester.runAsync(() => RoxasMapConfig.loadRoadNetwork());
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Street'), findsOneWidget);
    expect(find.text('3D'), findsOneWidget);

    await tester.tap(find.text('Street'));
    await tester.pump();
    expectNoLayoutError(tester);

    await tester.tap(find.text('3D'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminShellScreen renders desktop Admin Dashboard matching reference layout',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const adminUser = UserModel(
      id: 'admin-1',
      fullName: 'infrAksyon Admin',
      email: 'admin@infraksyon.local',
      phone: '09170000000',
      barangay: 'Paclasan',
      address: 'Municipal Engineering Office, Roxas',
      idType: 'Employee ID',
      status: 'approved',
      role: 'admin',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AdminShellScreen(initialUser: adminUser),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Admin Panel'), findsOneWidget);
    expect(find.text('Welcome back, Admin!'), findsOneWidget);
    expect(find.text('Total Reports'), findsOneWidget);
    expect(find.text('Registered Users'), findsOneWidget);
    expect(find.text('Reports Overview'), findsOneWidget);
    expect(find.text('Report Distribution'), findsOneWidget);
    expect(find.text('Recent Reports'), findsOneWidget);
    expect(find.text('Quick Actions'), findsOneWidget);
    expect(find.text('Activity Logs'), findsNothing);
  });

  testWidgets('AdminShellScreen adapts to Phone (360px) and Tablet (768px NavigationRail)',
      (WidgetTester tester) async {
    const adminUser = UserModel(
      id: 'admin-1',
      fullName: 'infrAksyon Admin',
      email: 'admin@infraksyon.local',
      phone: '09170000000',
      barangay: 'Paclasan',
      address: 'Municipal Engineering Office, Roxas',
      idType: 'Employee ID',
      status: 'approved',
      role: 'admin',
    );

    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Phone layout (360x780)
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AdminShellScreen(initialUser: adminUser),
      ),
    );
    await tester.pump();
    expectNoLayoutError(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(AppNavigationRail), findsNothing);

    // Tablet layout (768x1024)
    tester.view.physicalSize = const Size(768, 1024);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AdminShellScreen(initialUser: adminUser),
      ),
    );
    await tester.pump();
    expectNoLayoutError(tester);
    expect(find.byType(AppNavigationRail), findsOneWidget);
    expect(find.byType(AppSidebar), findsNothing);
  });

  testWidgets('MainShellScreen switches between Phone bottom bar, Tablet rail, and Laptop sidebar',
      (WidgetTester tester) async {
    const resident = UserModel(
      id: 'u-1',
      fullName: 'Juan Dela Cruz',
      email: 'test@infraksyon.local',
      phone: '09171234567',
      barangay: 'Paclasan',
      address: '124 Rizal St',
      idType: 'PhilSys',
      status: 'approved',
      role: 'resident',
    );

    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Phone
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MainShellScreen(initialUser: resident),
      ),
    );
    await tester.pump();
    expectNoLayoutError(tester);
    expect(find.byType(NavigationBar), findsOneWidget);

    // Tablet
    tester.view.physicalSize = const Size(768, 1024);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MainShellScreen(initialUser: resident),
      ),
    );
    await tester.pump();
    expectNoLayoutError(tester);
    expect(find.byType(AppNavigationRail), findsOneWidget);

    // Laptop
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MainShellScreen(initialUser: resident),
      ),
    );
    await tester.pump();
    expectNoLayoutError(tester);
    expect(find.byType(AppSidebar), findsOneWidget);
  });

  testWidgets('RegisterScreen renders basic fill-up form, age, OTP, password, and ID/Selfie camera tiles',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const RegisterScreen(),
      ),
    );
    await tester.pump();
    expectNoLayoutError(tester);

    expect(find.text('Create Resident Account'), findsOneWidget);
    expect(find.text('Age'), findsOneWidget);
    expect(find.text('Full Name (e.g. Juan Dela Cruz)'), findsOneWidget);
    expect(find.text('Gmail / Email address'), findsOneWidget);
    expect(find.text('Send Verification Code'), findsOneWidget);
    expect(find.text('Password (min 8 characters)'), findsOneWidget);
    expect(find.text('Re-type Password'), findsOneWidget);
    expect(find.text('Gov. ID Picture'), findsOneWidget);
    expect(find.text('Selfie Photo'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
  });
}
