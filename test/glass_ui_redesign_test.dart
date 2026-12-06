import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_nest/core/utils/theme/theme.dart';
import 'package:test_nest/core/widgets/glass_ui.dart';
import 'package:test_nest/feature/domain/common/presentation/screen/login/controller/login_controller.dart';
import 'package:test_nest/feature/domain/common/presentation/screen/roleSelection/role_selection_screen.dart';
import 'package:test_nest/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    pref = await SharedPreferences.getInstance();
  });

  group('Luminous Academic Glass Design System', () {
    testWidgets('Glass components render cleanly without overflow on 320x640', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      int navIndex = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ColorTheme.light,
          home: AdaptiveGlassScaffold(
            currentIndex: navIndex,
            onDestinationSelected: (i) => navIndex = i,
            appBar: const GlassAppBar(title: 'Test Nest Studio', subtitle: 'Batch A'),
            destinations: const [
              GlassNavItem(icon: Icons.home_outlined, label: 'Home'),
              GlassNavItem(icon: Icons.school_outlined, label: 'Students', badgeCount: 3),
              GlassNavItem(icon: Icons.person_outline, label: 'Profile'),
            ],
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const GlassProfileCard(
                    name: 'Aarav Sen',
                    subtitle: 'Apex Academy',
                    badgeText: 'Student',
                  ),
                  const SizedBox(height: 12),
                  const GlassSectionHeader(title: 'Overview', subtitle: 'Metrics'),
                  const Row(
                    children: [
                      Expanded(
                        child: GlassStatCard(
                          label: 'Exams',
                          value: '12',
                          numericValue: 12,
                          icon: Icons.assignment_outlined,
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: GlassStatCard(
                          label: 'Attendance',
                          value: '96%',
                          icon: Icons.fact_check_outlined,
                          accentColor: AppColors.mintDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const GlassInputField(label: 'Search', hint: 'Type here'),
                  const SizedBox(height: 12),
                  GlassListTile(
                    icon: Icons.notifications_outlined,
                    title: 'Published Notice',
                    subtitle: 'Exam schedule updated',
                    onTap: () {},
                  ),
                  const SizedBox(height: 12),
                  GlassButton(label: 'Continue', onPressed: () {}),
                  const SizedBox(height: 12),
                  const GlassSkeleton(height: 20),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Test Nest Studio'), findsOneWidget);
      expect(find.text('Aarav Sen'), findsOneWidget);
      expect(find.byType(GlassBottomNavigation), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AdaptiveGlassScaffold switches to NavigationRail on tablet (900x1200)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: ColorTheme.light,
          home: AdaptiveGlassScaffold(
            currentIndex: 0,
            onDestinationSelected: (_) {},
            destinations: const [
              GlassNavItem(icon: Icons.home_outlined, label: 'Home'),
              GlassNavItem(icon: Icons.school_outlined, label: 'Students'),
            ],
            body: GlassStateView.empty(
              title: 'No Records',
              message: 'Add your first student to begin.',
              actionLabel: 'Add Student',
              onAction: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(GlassBottomNavigation), findsNothing);
      expect(find.text('No Records'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Solid-surface fallback works when enableBackdropBlur is false', (
      tester,
    ) async {
      GlassSurfaceConfig.enableBackdropBlur = false;
      addTearDown(() => GlassSurfaceConfig.enableBackdropBlur = true);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GlassContainer(
              enableBlur: null,
              child: Text('Solid Fallback'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Solid Fallback'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('RoleSelectionScreen renders in landscape (844x390) without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: ColorTheme.light,
          home: ChangeNotifierProvider<LoginController>(
            create: (_) => LoginController(),
            child: const RoleSelectionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Owner Portal'), findsOneWidget);
      expect(find.text('Teacher Portal'), findsOneWidget);
      expect(find.text('Student Portal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
