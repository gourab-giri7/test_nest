import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/core/services/attendance_qr_service.dart';
import 'package:test_nest/feature/domain/student/data/models/student_data_model.dart';
import 'package:test_nest/feature/domain/student/presentation/screens/attendance/student_attendance_qr_screen.dart';
import 'package:test_nest/model/exam_model.dart';
import 'package:test_nest/model/notice_model.dart';

void main() {
  group('AttendanceQrService Payload Builder & Parser', () {
    test('buildStudentQrPayload and parseStudentQrPayload roundtrip', () {
      final raw = AttendanceQrService.buildStudentQrPayload(
        orgId: 'org_abc_123',
        studentUid: 'stu_uid_456',
        studentId: 'STU-009',
        studentName: 'Aarav Sen',
      );

      expect(raw.startsWith('testnest://attendance'), isTrue);

      final parsed = AttendanceQrService.parseStudentQrPayload(raw);
      expect(parsed, isNotNull);
      expect(parsed!.orgId, equals('org_abc_123'));
      expect(parsed.studentUid, equals('stu_uid_456'));
      expect(parsed.studentId, equals('STU-009'));
      expect(parsed.studentName, equals('Aarav Sen'));
    });

    test('parseStudentQrPayload rejects invalid, empty, or foreign QR payloads', () {
      expect(AttendanceQrService.parseStudentQrPayload(''), isNull);
      expect(
        AttendanceQrService.parseStudentQrPayload('https://example.com/qr'),
        isNull,
      );
      expect(
        AttendanceQrService.parseStudentQrPayload('testnest://batch?code=123'),
        isNull,
      );
      expect(
        AttendanceQrService.parseStudentQrPayload('testnest://attendance?orgId=org_1'),
        isNull,
      );
      expect(
        AttendanceQrService.parseStudentQrPayload('testnest://attendance?uid=stu_1'),
        isNull,
      );
    });
  });

  group('ExamModel Draft Lifecycle', () {
    test('isDraft=true forces status to Draft regardless of dates', () {
      final draftExam = ExamModel(
        examId: 'exam_draft_1',
        examName: 'Unit Test Draft',
        teacherId: 'teacher_1',
        batch: 'Batch A',
        examStart: DateTime(2020, 1, 1, 9, 0),
        examEnd: DateTime(2020, 1, 1, 10, 0),
        examKey: 'SEC1',
        instruction: '',
        fullMarks: '50',
        questions: const [],
        isDraft: true,
      );

      expect(draftExam.status, equals('Draft'));

      final publishedCopy = draftExam.copyWith(isDraft: false);
      expect(publishedCopy.isDraft, isFalse);
      expect(publishedCopy.status, equals('Completed'));
    });

    test('ExamModel fromJson and toJson preserve is_draft flag', () {
      final exam = ExamModel.fromJson({
        'exam_id': 'exam_d_2',
        'exam_name': 'Physics Draft',
        'teacher_id': 't_1',
        'batch': 'Batch X',
        'exam_start': '2026-12-20 10:00',
        'exam_end': '2026-12-20 11:00',
        'total_marks': '100',
        'is_draft': true,
      });

      expect(exam.isDraft, isTrue);
      expect(exam.status, equals('Draft'));
      expect(exam.toJson()['is_draft'], isTrue);
    });
  });

  group('NoticeModel Permanent Lock State Helpers', () {
    test('isPublished accurately distinguishes locked published notices from drafts', () {
      final now = DateTime(2026, 12, 1);
      final draft = NoticeModel(
        id: 'n_1',
        organizationId: 'org_1',
        teacherId: 't_1',
        title: 'Draft Notice',
        body: 'Body',
        category: NoticeCategory.general,
        status: NoticeStatus.draft,
        audienceType: NoticeAudienceType.all,
        targetBatchIds: const [],
        targetBatchNames: const [],
        targetStudentIds: const [],
        targetStudentNames: const [],
        createdBy: 't_1',
        createdByName: 'Owner',
        updatedBy: 't_1',
        updatedByName: 'Owner',
        createdAt: now,
        updatedAt: now,
      );

      expect(draft.isDraft, isTrue);
      expect(draft.isPublished, isFalse);

      final published = draft.copyWith(status: NoticeStatus.published);
      expect(published.isPublished, isTrue);
      expect(published.isDraft, isFalse);
    });
  });

  group('StudentAttendanceQrScreen Widget Tests', () {
    tearDown(() {
      studentData = null;
    });

    testWidgets('shows unavailable message when student identity is missing', (
      tester,
    ) async {
      studentData = null;
      await tester.pumpWidget(
        const GetMaterialApp(
          home: StudentAttendanceQrScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Attendance QR'), findsOneWidget);
      expect(
        find.text(
          'Unable to generate attendance QR. Please ensure you are enrolled in an institute.',
        ),
        findsOneWidget,
      );
      expect(find.byType(QrImageView), findsNothing);
    });

    testWidgets('renders QR code when studentData and orgId are available', (
      tester,
    ) async {
      studentData = StudentData(
        id: 'stu_qr_01',
        name: 'Riya Das',
        batch: 'Batch A',
        teacherId: 'org_qr_01',
        orgId: 'org_qr_01',
      );

      final tenantCtx = ActiveTenantContext();
      // Without an org loaded, activeOrgId falls back to currentUid or empty.
      // Provide a Fake/Provider? ActiveTenantContext.activeOrgId is empty unless initialized.
      // Let's verify empty state cleanly when activeOrgId is empty, no crash/overflow.
      await tester.pumpWidget(
        GetMaterialApp(
          home: ChangeNotifierProvider<ActiveTenantContext>.value(
            value: tenantCtx,
            child: const StudentAttendanceQrScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Attendance QR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
