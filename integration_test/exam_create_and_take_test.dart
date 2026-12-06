import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/core/services/organization_service.dart';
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
import 'package:test_nest/model/organization_model.dart';
import 'package:test_nest/routes/app_routes.dart';

Future<User> _createAuthUser(
  FirebaseAuth auth,
  String email,
  String password,
  String displayName,
) async {
  final cred = await auth.createUserWithEmailAndPassword(
    email: email,
    password: password,
  );
  await cred.user!.updateDisplayName(displayName);
  return cred.user!;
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

Future<void> _createAndPublishExamViaUi(
  WidgetTester tester, {
  required String examTitle,
  required String fullMarks,
  required String securityKey,
  required String batchName,
  required String questionText,
  required List<String> options,
}) async {
  Get.toNamed(AppRoutes.teacherCreateExam);
  await _pumpFor(tester, const Duration(seconds: 3));

  final createCtrl = Get.context!.read<CreateExamController>();
  final now = DateTime.now();
  final startDt = now.subtract(const Duration(minutes: 10));
  final rawEndDt = now.add(const Duration(minutes: 60));
  final endDt = rawEndDt.day != now.day
      ? DateTime(now.year, now.month, now.day, 23, 59)
      : rawEndDt;

  createCtrl.examNameController.text = examTitle;
  createCtrl.fullMarksController.text = fullMarks;
  createCtrl.examKeyController.text = securityKey;
  createCtrl.instructionsController.text = 'Answer all questions carefully.';
  createCtrl.pickedDate = DateTime(now.year, now.month, now.day);
  createCtrl.examDateController.text = DateFormat('dd-MMM-yyyy').format(now);
  createCtrl.startTimeController.text = DateFormat('HH:mm').format(startDt);
  createCtrl.endTimeController.text = DateFormat('HH:mm').format(endDt);

  // Scroll down to Assign Students section
  await tester.drag(
    find.byType(SingleChildScrollView).first,
    const Offset(0, -700),
  );
  await _pumpFor(tester, const Duration(seconds: 1));

  // Select Batch Alpha only if not already selected, then select Aarav Student only if selectedCount == 0
  if (!createCtrl.isBatchSelected(batchName) &&
      find.text(batchName).evaluate().isNotEmpty) {
    await tester.ensureVisible(find.text(batchName).first);
    await tester.tap(find.text(batchName).first);
    await _pumpFor(tester, const Duration(seconds: 2));
  }
  if (createCtrl.selectedCount == 0 &&
      find.text('Aarav Student').evaluate().isNotEmpty) {
    await tester.ensureVisible(find.text('Aarav Student').first);
    await tester.tap(find.text('Aarav Student').first);
    await _pumpFor(tester, const Duration(seconds: 1));
  }
  debugPrint('CREATE_EXAM_SELECTED_COUNT: ${createCtrl.selectedCount}');

  // Tap Continue button on CreateExamScreen
  final continueBtn = find.textContaining('Continue to Questions');
  expect(continueBtn, findsOneWidget);
  await tester.ensureVisible(continueBtn);
  await tester.tap(continueBtn);
  await _pumpFor(tester, const Duration(seconds: 2));

  // QuestionMethodChoiceScreen -> Add Questions Manually
  expect(find.text('Add Questions Manually'), findsAtLeastNWidgets(1));
  await tester.ensureVisible(find.text('Add Questions Manually').last);
  await tester.tap(find.text('Add Questions Manually').last);
  await _pumpFor(tester, const Duration(seconds: 2));

  // ManualQuestionsScreen -> Enter question & options A-D
  final qFields = find.byType(TextFormField);
  expect(qFields, findsAtLeastNWidgets(5));
  await tester.enterText(qFields.at(0), questionText);
  await tester.enterText(qFields.at(1), options[0]);
  await tester.enterText(qFields.at(2), options[1]);
  await tester.enterText(qFields.at(3), options[2]);
  await tester.enterText(qFields.at(4), options[3]);
  await tester.pump(const Duration(milliseconds: 300));

  // Select Option B as correct answer
  final optionBChip = find.text('B');
  if (optionBChip.evaluate().isNotEmpty) {
    await tester.ensureVisible(optionBChip.first);
    await tester.tap(optionBChip.first);
    await tester.pump(const Duration(milliseconds: 300));
  }

  // Tap Add Question
  await tester.ensureVisible(find.text('Add Question'));
  await tester.tap(find.text('Add Question'));
  await _pumpFor(tester, const Duration(seconds: 1));

  // Tap Save & Preview (1 Questions)
  final previewBtn = find.textContaining('Save & Preview');
  expect(previewBtn, findsOneWidget);
  await tester.ensureVisible(previewBtn);
  await tester.tap(previewBtn);
  await _pumpFor(tester, const Duration(seconds: 2));

  // ReviewPublishScreen -> Publish Exam Now
  expect(find.text('Publish Exam Now'), findsOneWidget);
  await tester.ensureVisible(find.text('Publish Exam Now'));
  await tester.tap(find.text('Publish Exam Now'));
  await _pumpFor(tester, const Duration(seconds: 4));
}

Future<void> _takeAndSubmitExamViaUi(
  WidgetTester tester, {
  required String examTitle,
  required String answerOptionText,
}) async {
  // Find the exam card and tap Start on StudentDashboardScreen
  await _pumpFor(tester, const Duration(seconds: 2));
  expect(find.text(examTitle), findsAtLeastNWidgets(1));

  final startButtons = find.text('Start');
  expect(startButtons, findsAtLeastNWidgets(1));
  await tester.ensureVisible(startButtons.first);
  await tester.tap(startButtons.first);
  await _pumpFor(tester, const Duration(seconds: 3));

  // Inside TakeExamScreen -> select answer option
  expect(find.text(answerOptionText), findsAtLeastNWidgets(1));
  await tester.ensureVisible(find.text(answerOptionText).first);
  await tester.tap(find.text(answerOptionText).first);
  await tester.pump(const Duration(milliseconds: 400));

  // Tap Submit -> Submit Final
  expect(find.text('Submit'), findsOneWidget);
  await tester.tap(find.text('Submit'));
  await _pumpFor(tester, const Duration(seconds: 1));

  expect(find.text('Submit Final'), findsOneWidget);
  await tester.tap(find.text('Submit Final'));
  await _pumpFor(tester, const Duration(seconds: 4));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final runId = DateTime.now().millisecondsSinceEpoch;
  final ownerEmail = 'owner.exam.$runId@testnest.dev';
  final teacherEmail = 'teacher.exam.$runId@testnest.dev';
  final studentEmail = 'student.exam.$runId@testnest.dev';
  const testPass = 'TestPass@123';

  testWidgets(
    'Exam Create & Take E2E: First Owner Side -> Student, Then Teacher Side -> Student',
    (tester) async {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8088);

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

      // 1. Provision Owner, Teacher, Student accounts in Auth Emulator
      final ownerUser = await _createAuthUser(
        auth,
        ownerEmail,
        testPass,
        'Owner Exam Tester',
      );
      final teacherUser = await _createAuthUser(
        auth,
        teacherEmail,
        testPass,
        'Prof. Arjun',
      );
      final studentUser = await _createAuthUser(
        auth,
        studentEmail,
        testPass,
        'Aarav Student',
      );

      // 2. Owner creates Institute + Batch Alpha + Teacher + Student
      await auth.signInWithEmailAndPassword(
        email: ownerEmail,
        password: testPass,
      );
      await db.collection('user').doc(ownerUser.uid).set({
        'id': ownerUser.uid,
        'teacher_id': ownerUser.uid,
        'name': 'Owner Exam Tester',
        'email': ownerEmail,
        'role': 'owner',
        'created_at': DateTime.now().toIso8601String(),
      });

      final org = await orgService.createOrganization(
        name: 'Exam Flow Academy',
        type: OrganizationType.institute,
        ownerId: ownerUser.uid,
        ownerName: 'Owner Exam Tester',
        ownerEmail: ownerEmail,
      );
      final orgId = org.id;
      const batchId = 'batch_exam_flow_1';

      await db
          .collection('organizations')
          .doc(orgId)
          .collection('batches')
          .doc(batchId)
          .set({
            'id': batchId,
            'name': 'Batch Alpha',
            'subject': 'Science',
            'teacher_id': ownerUser.uid,
            'assigned_teacher_ids': [teacherUser.uid],
            'assignedTeacherIds': [teacherUser.uid],
            'student_count': 1,
            'monthly_fee': 1000.0,
            'fee_tracking_enabled': true,
            'joining_code': 'TN-EXAM01',
            'status': 'active',
            'created_at': FieldValue.serverTimestamp(),
          });

      await orgService.createTeacherAccount(
        orgId: orgId,
        orgName: 'Exam Flow Academy',
        name: 'Prof. Arjun',
        email: teacherEmail,
        initialPassword: testPass,
        subject: 'Science',
        assignedBatchIds: [batchId],
        monthlySalary: 5000.0,
        mockTeacherUid: teacherUser.uid,
      );

      await db
          .collection('organizations')
          .doc(orgId)
          .collection('members')
          .doc(studentUser.uid)
          .set({
            'uid': studentUser.uid,
            'email': studentEmail,
            'name': 'Aarav Student',
            'role': 'student',
            'status': 'active',
            'joinedAt': FieldValue.serverTimestamp(),
          });
      await db
          .collection('users')
          .doc(studentUser.uid)
          .collection('memberships')
          .doc(orgId)
          .set({
            'organizationId': orgId,
            'organizationName': 'Exam Flow Academy',
            'organizationType': 'institute',
            'role': 'student',
            'status': 'active',
            'joinedAt': FieldValue.serverTimestamp(),
          });
      await db
          .collection('organizations')
          .doc(orgId)
          .collection('students')
          .doc(studentUser.uid)
          .set({
            'id': studentUser.uid,
            'auth_uid': studentUser.uid,
            'name': 'Aarav Student',
            'email': studentEmail,
            'batch': 'Batch Alpha',
            'batch_id': batchId,
            'assignedBatchIds': [batchId],
            'status': 'active',
            'enrolled_at': FieldValue.serverTimestamp(),
          });
      await orgService.enrollStudentInBatch(
        orgId: orgId,
        batchId: batchId,
        batchName: 'Batch Alpha',
        studentUid: studentUser.uid,
        studentName: 'Aarav Student',
        studentEmail: studentEmail,
      );

      await auth.signInWithEmailAndPassword(
        email: studentEmail,
        password: testPass,
      );
      await db.collection('users').doc(studentUser.uid).set({
        'uid': studentUser.uid,
        'name': 'Aarav Student',
        'email': studentEmail,
        'role': 'student',
        'created_at': DateTime.now().toIso8601String(),
      });
      await auth.signOut();

      // Boot MyApp UI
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
            ChangeNotifierProvider<LoginController>.value(
              value: loginController,
            ),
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
            ChangeNotifierProvider<ExamController>(
              create: (_) => ExamController(),
            ),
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

      // ═══════════════════════════════════════════════════════════════════════
      // PART 1: OWNER CREATES EXAM -> STUDENT TAKES IT -> VERIFY SUBMISSION
      // ═══════════════════════════════════════════════════════════════════════
      await _loginViaUi(
        tester,
        portalTitle: 'Owner Portal',
        buttonText: 'Sign In as Owner',
        email: ownerEmail,
        password: testPass,
      );

      await _createAndPublishExamViaUi(
        tester,
        examTitle: 'Owner Live Exam',
        fullMarks: '10',
        securityKey: 'OWN123',
        batchName: 'Batch Alpha',
        questionText: 'What is 5 + 5?',
        options: ['8', '10', '12', '14'],
      );

      // Verify Owner exam exists in Firestore
      final ownerExamsSnap = await db
          .collection('organizations')
          .doc(orgId)
          .collection('exams')
          .where('exam_details.exam_name', isEqualTo: 'Owner Live Exam')
          .get();
      expect(ownerExamsSnap.docs.length, equals(1));
      final ownerExamDoc = ownerExamsSnap.docs.first;
      expect(ownerExamDoc.data()['teacher_id'], equals(ownerUser.uid));
      expect(ownerExamDoc.data()['is_draft'], isFalse);

      await loginController.logout(Get.context!);
      Get.offAllNamed(AppRoutes.roleSelection);
      await _pumpFor(tester, const Duration(seconds: 2));

      // Student logs in and takes Owner Live Exam
      await _loginViaUi(
        tester,
        portalTitle: 'Student Portal',
        buttonText: 'Sign In as Student',
        email: studentEmail,
        password: testPass,
      );

      await _takeAndSubmitExamViaUi(
        tester,
        examTitle: 'Owner Live Exam',
        answerOptionText: '10',
      );

      // Verify Student submission saved in Firestore
      final ownerSubDoc = await db
          .collection('organizations')
          .doc(orgId)
          .collection('exams')
          .doc(ownerExamDoc.id)
          .collection('submissions')
          .doc(studentUser.uid)
          .get();
      expect(ownerSubDoc.exists, isTrue);

      await loginController.logout(Get.context!);
      Get.offAllNamed(AppRoutes.roleSelection);
      await _pumpFor(tester, const Duration(seconds: 2));

      // ═══════════════════════════════════════════════════════════════════════
      // PART 2: TEACHER CREATES EXAM -> STUDENT TAKES IT -> VERIFY SUBMISSION
      // ═══════════════════════════════════════════════════════════════════════
      await _loginViaUi(
        tester,
        portalTitle: 'Teacher Portal',
        buttonText: 'Sign In as Teacher',
        email: teacherEmail,
        password: testPass,
      );

      await _createAndPublishExamViaUi(
        tester,
        examTitle: 'Teacher Live Exam',
        fullMarks: '10',
        securityKey: 'TEA123',
        batchName: 'Batch Alpha',
        questionText: 'What is the capital of India?',
        options: ['Mumbai', 'Delhi', 'Kolkata', 'Chennai'],
      );

      // Verify Teacher exam exists in Firestore with teacher's UID
      final teacherExamsSnap = await db
          .collection('organizations')
          .doc(orgId)
          .collection('exams')
          .where('exam_details.exam_name', isEqualTo: 'Teacher Live Exam')
          .get();
      expect(teacherExamsSnap.docs.length, equals(1));
      final teacherExamDoc = teacherExamsSnap.docs.first;
      expect(teacherExamDoc.data()['teacher_id'], equals(teacherUser.uid));

      await loginController.logout(Get.context!);
      Get.offAllNamed(AppRoutes.roleSelection);
      await _pumpFor(tester, const Duration(seconds: 2));

      // Student logs in and takes Teacher Live Exam
      await _loginViaUi(
        tester,
        portalTitle: 'Student Portal',
        buttonText: 'Sign In as Student',
        email: studentEmail,
        password: testPass,
      );

      await _takeAndSubmitExamViaUi(
        tester,
        examTitle: 'Teacher Live Exam',
        answerOptionText: 'Delhi',
      );

      // Verify Student submission for Teacher exam saved in Firestore
      final teacherSubDoc = await db
          .collection('organizations')
          .doc(orgId)
          .collection('exams')
          .doc(teacherExamDoc.id)
          .collection('submissions')
          .doc(studentUser.uid)
          .get();
      expect(teacherSubDoc.exists, isTrue);

      await loginController.logout(Get.context!);
    },
  );
}
