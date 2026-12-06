import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:test_nest/core/services/tenant_path_resolver.dart';
import 'package:test_nest/model/attendance_model.dart';

class StudentAttendanceQrPayload {
  final String orgId;
  final String studentUid;
  final String studentId;
  final String studentName;

  const StudentAttendanceQrPayload({
    required this.orgId,
    required this.studentUid,
    required this.studentId,
    required this.studentName,
  });
}

class AttendanceQrScanResult {
  final bool success;
  final bool isDuplicate;
  final String message;
  final String? studentName;

  const AttendanceQrScanResult({
    required this.success,
    this.isDuplicate = false,
    required this.message,
    this.studentName,
  });
}

class AttendanceQrService {
  final FirebaseFirestore _firestore;

  AttendanceQrService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Builds the unique QR payload string for a student's attendance pass.
  static String buildStudentQrPayload({
    required String orgId,
    required String studentUid,
    String studentId = '',
    String studentName = '',
  }) {
    final uri = Uri(
      scheme: 'testnest',
      host: 'attendance',
      queryParameters: {
        'orgId': orgId.trim(),
        'uid': studentUid.trim(),
        if (studentId.trim().isNotEmpty) 'sid': studentId.trim(),
        if (studentName.trim().isNotEmpty) 'name': studentName.trim(),
      },
    );
    return uri.toString();
  }

  /// Parses and validates a scanned QR string as a student attendance pass.
  static StudentAttendanceQrPayload? parseStudentQrPayload(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'testnest' || uri.host != 'attendance') {
      return null;
    }

    final orgId = (uri.queryParameters['orgId'] ?? '').trim();
    final uid = (uri.queryParameters['uid'] ?? '').trim();
    if (orgId.isEmpty || uid.isEmpty) return null;

    return StudentAttendanceQrPayload(
      orgId: orgId,
      studentUid: uid,
      studentId: (uri.queryParameters['sid'] ?? uid).trim(),
      studentName: (uri.queryParameters['name'] ?? 'Student').trim(),
    );
  }

  /// Validates the scanned student QR against the active institute, batch,
  /// student status, and existing attendance records, then marks Present.
  Future<AttendanceQrScanResult> markAttendanceFromQr({
    required String rawQr,
    required String activeOrgId,
    required String batchId,
    required String batchName,
    required DateTime date,
    required String markedByUid,
    required String markedByName,
  }) async {
    final payload = parseStudentQrPayload(rawQr);
    if (payload == null) {
      return const AttendanceQrScanResult(
        success: false,
        message: 'Invalid QR code. Please scan a valid Test Nest Student QR.',
      );
    }

    if (activeOrgId.trim().isEmpty || payload.orgId != activeOrgId.trim()) {
      return const AttendanceQrScanResult(
        success: false,
        message:
            'Cross-institute error: This student belongs to a different institute.',
      );
    }

    // Validate active student membership & batch enrollment
    final memberSnap = await _firestore
        .collection('organizations')
        .doc(activeOrgId)
        .collection('members')
        .doc(payload.studentUid)
        .get();

    if (!memberSnap.exists || memberSnap.data() == null) {
      return const AttendanceQrScanResult(
        success: false,
        message: 'Student is not an active member of this institute.',
      );
    }

    final memberData = memberSnap.data()!;
    final status =
        (memberData['status'] ?? 'active').toString().trim().toLowerCase();
    final role = (memberData['role'] ?? '').toString().trim().toLowerCase();
    final studentName =
        (memberData['name'] ?? payload.studentName).toString().trim();

    if (role != 'student') {
      return const AttendanceQrScanResult(
        success: false,
        message: 'Scanned QR does not belong to a student account.',
      );
    }

    if (status == 'suspended' || status == 'blocked') {
      return AttendanceQrScanResult(
        success: false,
        studentName: studentName,
        message: 'Cannot mark attendance: $studentName is currently blocked.',
      );
    }

    final rawBatches = memberData['assignedBatchIds'];
    final assignedBatches = rawBatches is List
        ? rawBatches.map((e) => e.toString().trim()).toSet()
        : <String>{};

    if (!assignedBatches.contains(batchId)) {
      return AttendanceQrScanResult(
        success: false,
        studentName: studentName,
        message: '$studentName is not enrolled in $batchName.',
      );
    }

    // Check for duplicate attendance in this batch session/date
    final dateKey = AttendanceRecordModel.formatDateKey(date);
    final docId = '${batchId}_${payload.studentUid}_$dateKey';
    final resolver = TenantPathResolver(
      explicitOrgId: activeOrgId,
      explicitIsInstitute: true,
    );
    final attendanceRef = _firestore
        .collection(resolver.attendancePath())
        .doc(docId);

    final existingSnap = await attendanceRef.get();
    if (existingSnap.exists) {
      return AttendanceQrScanResult(
        success: false,
        isDuplicate: true,
        studentName: studentName,
        message: 'Duplicate prevented: $studentName is already marked for $dateKey.',
      );
    }

    final record = AttendanceRecordModel(
      id: docId,
      teacherId: markedByUid,
      organizationId: activeOrgId,
      batchId: batchId,
      batchName: batchName,
      studentId: payload.studentUid,
      studentName: studentName,
      date: DateTime(date.year, date.month, date.day),
      dateKey: dateKey,
      status: AttendanceStatus.present,
      markedBy: markedByUid,
      markedByName: markedByName,
      remarks: 'Marked via QR Scanner',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final data = record.toMap();
    data['mode'] = 'qr';
    await attendanceRef.set(data);

    return AttendanceQrScanResult(
      success: true,
      studentName: studentName,
      message: 'Attendance marked Present for $studentName ($batchName).',
    );
  }
}
