import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/core/services/attendance_qr_service.dart';
import 'package:test_nest/core/services/notice_service.dart';
import 'package:test_nest/core/services/organization_service.dart';
import 'package:test_nest/core/services/tenant_path_resolver.dart';
import 'package:test_nest/feature/domain/common/presentation/screen/login/controller/login_controller.dart';
import 'package:test_nest/feature/domain/student/presentation/screens/dashboard/controller/student_dashboard_controller.dart';
import 'package:test_nest/feature/domain/student/presentation/screens/examHistory/controller/exam_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/CreateExam/controller/create_exam_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/addStudents/controller/add_student_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/allStudents/controller/student_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/dashboard/controller/dasboard_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/exams/controller/teacher_exam_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/fileUpload/controller/file_upload_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/reviewPublishExam/controller/publishExamController.dart';
import 'package:test_nest/firebase_options.dart';
import 'package:test_nest/main.dart' as app_main;
import 'package:test_nest/model/notice_model.dart';
import 'package:test_nest/model/organization_model.dart';
import 'package:test_nest/routes/app_routes.dart';

Future<User> _ensureAuthUser(
  FirebaseAuth auth,
  String email,
  String password,
  String displayName,
) async {
  try {
    final cred = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await cred.user!.updateDisplayName(displayName);
    return cred.user!;
  } on FirebaseAuthException catch (e) {
    if (e.code == 'email-already-in-use') {
      final cred = await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return cred.user!;
    }
    rethrow;
  }
}

Future<void> _pumpFor(WidgetTester tester, Duration total) async {
  final end = DateTime.now().add(total);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _loginViaUi(
  WidgetTester tester, {
  required String portalTitle,
  required String buttonText,
  required String email,
  required String password,
}) async {
  // If on splash or role selection, wait briefly for RoleSelectionScreen
  for (int i = 0; i < 20; i++) {
    if (find.text(portalTitle).evaluate().isNotEmpty) break;
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(find.text(portalTitle), findsOneWidget);
  await tester.ensureVisible(find.text(portalTitle));
  await tester.tap(find.text(portalTitle));
  await _pumpFor(tester, const Duration(seconds: 1));

  final fields = find.byType(TextFormField);
  expect(fields, findsAtLeastNWidgets(2));
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);
  await tester.pump(const Duration(milliseconds: 300));

  final signInBtn = find.text(buttonText);
  await tester.ensureVisible(signInBtn);
  await tester.tap(signInBtn);
  await _pumpFor(tester, const Duration(seconds: 4));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final runId = DateTime.now().millisecondsSinceEpoch;
  final ownerEmail = 'owner.$runId@testnest.dev';
  final teacher1Email = 'teacher1.$runId@testnest.dev';
  final teacher2Email = 'teacher2.$runId@testnest.dev';
  final student1Email = 'student1.$runId@testnest.dev';
  final student2Email = 'student2.$runId@testnest.dev';
  const testPass = 'TestPass@123';

  late String ownerUid;
  late String teacher1Uid;
  late String teacher2Uid;
  late String student1Uid;
  late String student2Uid;
  late String orgId;
  late String batchAlphaId;
  late String batchBetaId;

  testWidgets('Full End-to-End Validation: Owner, Teacher, Student & Security', (
    tester,
  ) async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8088);

    // Ignore benign FlutterFire Android EventChannel cancel race on transaction streams
    final origFlutterOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final msg = details.exceptionAsString();
      if (msg.contains('MissingPluginException') &&
          msg.contains('plugins.flutter.io/firebase_firestore/transaction/')) {
        return;
      }
      origFlutterOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = origFlutterOnError);

    app_main.pref = await SharedPreferences.getInstance();
    await app_main.pref.clear();

    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;
    final orgService = OrganizationService(firestore: db);

    // ── 1. Create 5 real accounts in Auth Emulator ─────────────────────────
    final ownerUser = await _ensureAuthUser(
      auth,
      ownerEmail,
      testPass,
      'E2E Owner',
    );
    ownerUid = ownerUser.uid;

    final t1User = await _ensureAuthUser(
      auth,
      teacher1Email,
      testPass,
      'Prof. Arjun',
    );
    teacher1Uid = t1User.uid;

    final t2User = await _ensureAuthUser(
      auth,
      teacher2Email,
      testPass,
      'Prof. Meera',
    );
    teacher2Uid = t2User.uid;

    final s1User = await _ensureAuthUser(
      auth,
      student1Email,
      testPass,
      'Aarav Student',
    );
    student1Uid = s1User.uid;

    final s2User = await _ensureAuthUser(
      auth,
      student2Email,
      testPass,
      'Diya Student',
    );
    student2Uid = s2User.uid;

    // ── 2. Sign in as Owner & provision Institute, Batches, Teachers, Students
    await auth.signInWithEmailAndPassword(email: ownerEmail, password: testPass);

    await db.collection('user').doc(ownerUid).set({
      'id': ownerUid,
      'teacher_id': ownerUid,
      'name': 'E2E Owner',
      'email': ownerEmail,
      'role': 'owner',
      'created_at': DateTime.now().toIso8601String(),
    });

    final org = await orgService.createOrganization(
      name: 'Apex Validation Academy',
      type: OrganizationType.institute,
      ownerId: ownerUid,
      ownerName: 'E2E Owner',
      ownerEmail: ownerEmail,
    );
    orgId = org.id;

    // Create 2 batches
    batchAlphaId = 'batch_alpha_e2e';
    batchBetaId = 'batch_beta_e2e';
    await db
        .collection('organizations')
        .doc(orgId)
        .collection('batches')
        .doc(batchAlphaId)
        .set({
          'id': batchAlphaId,
          'name': 'Batch Alpha',
          'subject': 'Physics',
          'teacher_id': ownerUid,
          'assigned_teacher_ids': [teacher1Uid],
          'assignedTeacherIds': [teacher1Uid],
          'student_count': 1,
          'monthly_fee': 1000.0,
          'fee_tracking_enabled': true,
          'joining_code': 'TN-ALPHA1',
          'status': 'active',
          'created_at': FieldValue.serverTimestamp(),
        });

    await db
        .collection('organizations')
        .doc(orgId)
        .collection('batches')
        .doc(batchBetaId)
        .set({
          'id': batchBetaId,
          'name': 'Batch Beta',
          'subject': 'Chemistry',
          'teacher_id': ownerUid,
          'assigned_teacher_ids': [teacher1Uid, teacher2Uid],
          'assignedTeacherIds': [teacher1Uid, teacher2Uid],
          'student_count': 2,
          'monthly_fee': 1500.0,
          'fee_tracking_enabled': true,
          'joining_code': 'TN-BETA02',
          'status': 'active',
          'created_at': FieldValue.serverTimestamp(),
        });

    // Provision Teacher 1 & Teacher 2 via real OrganizationService.createTeacherAccount
    await orgService.createTeacherAccount(
      orgId: orgId,
      orgName: 'Apex Validation Academy',
      name: 'Prof. Arjun',
      email: teacher1Email,
      initialPassword: testPass,
      subject: 'Physics',
      assignedBatchIds: [batchAlphaId, batchBetaId],
      monthlySalary: 5000.0,
      mockTeacherUid: teacher1Uid,
    );
    await orgService.createTeacherAccount(
      orgId: orgId,
      orgName: 'Apex Validation Academy',
      name: 'Prof. Meera',
      email: teacher2Email,
      initialPassword: testPass,
      subject: 'Chemistry',
      assignedBatchIds: [batchBetaId],
      monthlySalary: 4000.0,
      mockTeacherUid: teacher2Uid,
    );

    // Provision Student 1 (Batch Alpha + Batch Beta) & Student 2 (Batch Beta)
    for (final s in [
      {
        'uid': student1Uid,
        'name': 'Aarav Student',
        'email': student1Email,
        'batches': [batchAlphaId, batchBetaId],
        'batchNames': ['Batch Alpha', 'Batch Beta'],
      },
      {
        'uid': student2Uid,
        'name': 'Diya Student',
        'email': student2Email,
        'batches': [batchBetaId],
        'batchNames': ['Batch Beta'],
      },
    ]) {
      final uid = s['uid'] as String;
      final name = s['name'] as String;
      final email = s['email'] as String;
      final bIds = s['batches'] as List<String>;
      final bNames = s['batchNames'] as List<String>;

      await db.collection('organizations').doc(orgId).collection('members').doc(uid).set({
        'uid': uid,
        'email': email,
        'name': name,
        'role': 'student',
        'status': 'active',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      await db.collection('users').doc(uid).collection('memberships').doc(orgId).set({
        'organizationId': orgId,
        'organizationName': 'Apex Validation Academy',
        'organizationType': 'institute',
        'role': 'student',
        'status': 'active',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      await db.collection('organizations').doc(orgId).collection('students').doc(uid).set({
        'id': uid,
        'auth_uid': uid,
        'name': name,
        'email': email,
        'batch': bNames.first,
        'batch_id': bIds.first,
        'assignedBatchIds': bIds,
        'status': 'active',
        'enrolled_at': FieldValue.serverTimestamp(),
      });
      for (int i = 0; i < bIds.length; i++) {
        await orgService.enrollStudentInBatch(
          orgId: orgId,
          batchId: bIds[i],
          batchName: bNames[i],
          studentUid: uid,
          studentName: name,
          studentEmail: email,
        );
      }
    }

    // Write each student's own users/{uid} profile while authenticated as that student
    for (final s in [
      {'email': student1Email, 'name': 'Aarav Student', 'uid': student1Uid},
      {'email': student2Email, 'name': 'Diya Student', 'uid': student2Uid},
    ]) {
      await auth.signInWithEmailAndPassword(
        email: s['email']!,
        password: testPass,
      );
      await db.collection('users').doc(s['uid']!).set({
        'uid': s['uid'],
        'name': s['name'],
        'email': s['email'],
        'role': 'student',
        'created_at': DateTime.now().toIso8601String(),
      });
    }
    await auth.signInWithEmailAndPassword(email: ownerEmail, password: testPass);

    // Seed Exams (Owner exam, Teacher 1 exam, Teacher 2 exam) + Question + Result
    final now = DateTime.now();
    await db.collection('organizations').doc(orgId).collection('exams').doc('exam_owner_01').set({
      'exam_id': 'exam_owner_01',
      'exam_name': 'E2E Institute Midterm',
      'teacher_id': ownerUid,
      'teacher_name': 'E2E Owner',
      'batch': 'Batch Alpha, Batch Beta',
      'batches': ['Batch Alpha', 'Batch Beta'],
      'assignedBatchIds': [batchAlphaId, batchBetaId],
      'assigned_student_ids': [student1Uid, student2Uid],
      'full_marks': '20',
      'exam_key': 'KEY01',
      'instruction': 'Answer all questions',
      'exam_start': now.subtract(const Duration(minutes: 30)).toIso8601String(),
      'exam_end': now.add(const Duration(hours: 2)).toIso8601String(),
      'result_published': true,
      'is_draft': false,
      'questions': [
        {
          'question': 'What is 2 + 2?',
          'options': ['3', '4', '5', '6'],
          'correct_option': 'B',
        },
      ],
      'created_at': FieldValue.serverTimestamp(),
    });

    await db.collection('organizations').doc(orgId).collection('exams').doc('exam_t1_01').set({
      'exam_id': 'exam_t1_01',
      'exam_name': 'Teacher 1 Physics Quiz',
      'teacher_id': teacher1Uid,
      'teacher_name': 'Prof. Arjun',
      'batch': 'Batch Alpha',
      'batches': ['Batch Alpha'],
      'assignedBatchIds': [batchAlphaId],
      'assigned_student_ids': [student1Uid],
      'full_marks': '10',
      'exam_key': 'T1KEY',
      'instruction': 'Physics quiz',
      'exam_start': now.add(const Duration(days: 1)).toIso8601String(),
      'exam_end': now.add(const Duration(days: 1, hours: 1)).toIso8601String(),
      'result_published': false,
      'is_draft': false,
      'questions': [],
      'created_at': FieldValue.serverTimestamp(),
    });

    await db.collection('organizations').doc(orgId).collection('exams').doc('exam_t2_01').set({
      'exam_id': 'exam_t2_01',
      'exam_name': 'Teacher 2 Chemistry Quiz',
      'teacher_id': teacher2Uid,
      'teacher_name': 'Prof. Meera',
      'batch': 'Batch Beta',
      'batches': ['Batch Beta'],
      'assignedBatchIds': [batchBetaId],
      'assigned_student_ids': [student1Uid, student2Uid],
      'full_marks': '10',
      'exam_key': 'T2KEY',
      'instruction': 'Chemistry quiz',
      'exam_start': now.add(const Duration(days: 2)).toIso8601String(),
      'exam_end': now.add(const Duration(days: 2, hours: 1)).toIso8601String(),
      'result_published': false,
      'is_draft': false,
      'questions': [],
      'created_at': FieldValue.serverTimestamp(),
    });

    // Sign out before booting MyApp UI so RoleSelectionScreen is shown
    await auth.signOut();

    final activeTenantContext = ActiveTenantContext();
    final loginController = LoginController(
      initialIsLogined: false,
      initialRole: '',
    );
    Get.reset();
    Get.put<LoginController>(loginController, permanent: true);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ActiveTenantContext>.value(
            value: activeTenantContext,
          ),
          ChangeNotifierProvider<LoginController>.value(value: loginController),
          ChangeNotifierProvider<AddStudentController>(
            create: (_) => AddStudentController(),
          ),
          ChangeNotifierProvider<CreateExamController>(
            create: (_) => CreateExamController(),
          ),
          ChangeNotifierProvider<TeacherExamController>(
            create: (_) => TeacherExamController(),
          ),
          ChangeNotifierProvider<DasboardController>(
            create: (_) => DasboardController(),
          ),
          ChangeNotifierProvider<StudentController>(
            create: (_) => StudentController(),
          ),
          ChangeNotifierProvider<StudentDashboardController>(
            create: (_) => StudentDashboardController(),
          ),
          ChangeNotifierProvider<ExamController>(create: (_) => ExamController()),
          ChangeNotifierProvider<FileUploadController>(
            create: (_) => FileUploadController(),
          ),
          ChangeNotifierProvider<Publishexamcontroller>(
            create: (_) => Publishexamcontroller(),
          ),
        ],
        child: const app_main.MyApp(),
      ),
    );
    await _pumpFor(tester, const Duration(seconds: 3));

    // ── 3. OWNER E2E UI VALIDATION ──────────────────────────────────────────
    await _loginViaUi(
      tester,
      portalTitle: 'Owner Portal',
      buttonText: 'Sign In as Owner',
      email: ownerEmail,
      password: testPass,
    );
    expect(find.text('Apex Validation Academy'), findsAtLeastNWidgets(1));
    expect(find.text('Institute Health Snapshot'), findsOneWidget);
    expect(find.text('Operations Dock'), findsOneWidget);
    debugPrint('SCREENSHOT_READY:owner');
    await _pumpFor(tester, const Duration(seconds: 4));

    // Verify Owner can open All Institute Exams and sees Teacher 1 & Teacher 2 exams
    Get.toNamed(AppRoutes.teacherExams);
    await _pumpFor(tester, const Duration(seconds: 3));
    expect(find.text('E2E Institute Midterm'), findsOneWidget);
    expect(find.text('Teacher 1 Physics Quiz'), findsOneWidget);
    expect(find.text('Teacher 2 Chemistry Quiz'), findsOneWidget);
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));

    // Verify Owner Manual Attendance & Firestore persistence
    Get.toNamed(AppRoutes.batchAttendance, arguments: {'batchId': batchAlphaId});
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.text('Mark Attendance'), findsOneWidget);
    expect(find.text('Aarav Student'), findsOneWidget);
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));

    // Verify QR Attendance Scanner + Duplicate Prevention + Firestore verification
    final qrService = AttendanceQrService(firestore: db);
    final qrPayload = AttendanceQrService.buildStudentQrPayload(
      orgId: orgId,
      studentUid: student1Uid,
      studentId: student1Uid,
      studentName: 'Aarav Student',
    );
    final scan1 = await qrService.markAttendanceFromQr(
      rawQr: qrPayload,
      activeOrgId: orgId,
      batchId: batchAlphaId,
      batchName: 'Batch Alpha',
      date: now,
      markedByUid: ownerUid,
      markedByName: 'E2E Owner',
    );
    expect(scan1.success, isTrue);

    final scanDup = await qrService.markAttendanceFromQr(
      rawQr: qrPayload,
      activeOrgId: orgId,
      batchId: batchAlphaId,
      batchName: 'Batch Alpha',
      date: now,
      markedByUid: ownerUid,
      markedByName: 'E2E Owner',
    );
    expect(scanDup.success, isFalse);
    expect(scanDup.isDuplicate, isTrue);

    // Verify Firestore backend attendance record exists with mode == 'qr'
    final dateKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final attDoc = await db
        .collection('organizations')
        .doc(orgId)
        .collection('attendance')
        .doc('${batchAlphaId}_${student1Uid}_$dateKey')
        .get();
    expect(attDoc.exists, isTrue);
    expect(attDoc.data()?['mode'], equals('qr'));
    expect(attDoc.data()?['status'], equals('present'));

    // Verify Notice Publishing & Permanent Lock Rule in Firestore + Service
    final noticeResolver = TenantPathResolver(
      explicitOrgId: orgId,
      explicitIsInstitute: true,
    );
    final noticeService = NoticeService(firestore: db);
    final pubNotice = await noticeService.createNotice(
      resolver: noticeResolver,
      notice: NoticeModel(
        id: '',
        organizationId: orgId,
        teacherId: ownerUid,
        title: 'E2E Published Notice',
        body: 'Institute holiday tomorrow.',
        category: NoticeCategory.holiday,
        status: NoticeStatus.published,
        audienceType: NoticeAudienceType.all,
        targetBatchIds: const [],
        targetBatchNames: const [],
        targetStudentIds: const [],
        targetStudentNames: const [],
        createdBy: ownerUid,
        createdByName: 'E2E Owner',
        updatedBy: ownerUid,
        updatedByName: 'E2E Owner',
        createdAt: now,
        updatedAt: now,
        publishedAt: now,
      ),
    );
    await expectLater(
      noticeService.updateNotice(
        resolver: noticeResolver,
        notice: pubNotice.copyWith(body: 'Edited'),
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      noticeService.deleteNotice(
        resolver: noticeResolver,
        noticeId: pubNotice.id,
      ),
      throwsA(isA<StateError>()),
    );

    // Verify NoticeDetailScreen shows Locked badge
    Get.toNamed(AppRoutes.noticeDetail, arguments: pubNotice);
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.text('Locked'), findsOneWidget);
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));

    // Sign out Owner & return to RoleSelectionScreen
    await loginController.logout(Get.context!);
    Get.offAllNamed(AppRoutes.roleSelection);
    await _pumpFor(tester, const Duration(seconds: 2));

    // ── 4. TEACHER 1 E2E UI VALIDATION ──────────────────────────────────────
    await _loginViaUi(
      tester,
      portalTitle: 'Teacher Portal',
      buttonText: 'Sign In as Teacher',
      email: teacher1Email,
      password: testPass,
    );
    expect(find.text('Apex Validation Academy'), findsAtLeastNWidgets(1));
    expect(find.text("Today's Teaching Overview"), findsOneWidget);
    debugPrint('SCREENSHOT_READY:teacher');
    await _pumpFor(tester, const Duration(seconds: 4));

    // Switch to Batches tab and verify assigned batches
    if (find.text('Batches').evaluate().isNotEmpty) {
      await tester.tap(find.text('Batches').last);
      await _pumpFor(tester, const Duration(seconds: 2));
      expect(find.text('Batch Alpha'), findsAtLeastNWidgets(1));
      expect(find.text('Batch Beta'), findsAtLeastNWidgets(1));
    }

    // Verify Teacher 1 sees Teacher 2's exam as View-Only
    Get.toNamed(AppRoutes.teacherExams);
    await _pumpFor(tester, const Duration(seconds: 3));
    expect(find.text('Teacher 2 Chemistry Quiz'), findsOneWidget);
    if (find.byType(TextField).evaluate().isNotEmpty) {
      await tester.enterText(find.byType(TextField).first, 'Teacher 2');
      await _pumpFor(tester, const Duration(seconds: 1));
    }
    await tester.ensureVisible(find.text('View Details').first);
    await tester.tap(find.text('View Details').first);
    await _pumpFor(tester, const Duration(seconds: 3));
    expect(
      find.textContaining('Read-only view'),
      findsAtLeastNWidgets(1),
    );
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));

    // Verify Teacher Manual Attendance is blocked (Owner-Only)
    Get.toNamed(AppRoutes.batchAttendance, arguments: {'batchId': batchAlphaId});
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.text('Manual Attendance is Owner-Only'), findsOneWidget);
    expect(find.text('Open QR Attendance Scanner'), findsOneWidget);
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));

    // Verify Teacher unauthorized fee access rejected by Firestore Rules
    await expectLater(
      db.collection('organizations').doc(orgId).collection('feeRecords').get(),
      throwsA(isA<FirebaseException>()),
    );

    // Sign out Teacher 1 & return to RoleSelectionScreen
    await loginController.logout(Get.context!);
    Get.offAllNamed(AppRoutes.roleSelection);
    await _pumpFor(tester, const Duration(seconds: 2));

    // Test Blocked Teacher Login Rejection
    await auth.signInWithEmailAndPassword(email: ownerEmail, password: testPass);
    await orgService.suspendMember(orgId: orgId, memberUid: teacher1Uid);
    await auth.signOut();

    await _loginViaUi(
      tester,
      portalTitle: 'Teacher Portal',
      buttonText: 'Sign In as Teacher',
      email: teacher1Email,
      password: testPass,
    );
    // Must NOT enter dashboard; FirebaseAuth must be signed out
    expect(auth.currentUser, isNull);
    expect(find.text('Sign In as Teacher'), findsOneWidget);

    // Reactivate Teacher 1
    await auth.signInWithEmailAndPassword(email: ownerEmail, password: testPass);
    await orgService.reactivateMember(orgId: orgId, memberUid: teacher1Uid);
    await auth.signOut();
    Get.offAllNamed(AppRoutes.roleSelection);
    await _pumpFor(tester, const Duration(seconds: 2));

    // ── 5. STUDENT 1 E2E UI VALIDATION ──────────────────────────────────────
    await _loginViaUi(
      tester,
      portalTitle: 'Student Portal',
      buttonText: 'Sign In as Student',
      email: student1Email,
      password: testPass,
    );
    expect(find.text('Apex Validation Academy'), findsAtLeastNWidgets(1));
    expect(find.text('Personal Study Pass'), findsOneWidget);
    debugPrint('SCREENSHOT_READY:student');
    await _pumpFor(tester, const Duration(seconds: 4));

    // Open Student Attendance QR Screen
    Get.toNamed(AppRoutes.studentAttendanceQr);
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.text('My Attendance QR'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));

    // Open Student Notice Inbox and verify real-time published notice appears
    Get.toNamed(
      AppRoutes.studentNoticeInbox,
      arguments: {
        'studentUid': student1Uid,
        'enrolledBatchIds': [batchAlphaId, batchBetaId],
      },
    );
    await _pumpFor(tester, const Duration(seconds: 4));
    expect(find.text('E2E Published Notice'), findsOneWidget);
    Get.back();
    await _pumpFor(tester, const Duration(seconds: 1));

    // Verify Student unauthorized write to exams rejected by Firestore Rules
    await expectLater(
      db.collection('organizations').doc(orgId).collection('exams').doc('rogue_exam').set({'exam_name': 'Hacked'}),
      throwsA(isA<FirebaseException>()),
    );

    await loginController.logout(Get.context!);
    await _pumpFor(tester, const Duration(seconds: 1));
  });
}
