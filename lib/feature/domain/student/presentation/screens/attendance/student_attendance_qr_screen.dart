import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/core/services/attendance_qr_service.dart';
import 'package:test_nest/core/utils/theme/theme.dart';
import 'package:test_nest/core/widgets/glass_ui.dart';
import 'package:test_nest/feature/domain/student/data/models/student_data_model.dart';

class StudentAttendanceQrScreen extends StatelessWidget {
  const StudentAttendanceQrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    ActiveTenantContext? tenantCtx;
    try {
      tenantCtx = context.watch<ActiveTenantContext>();
    } catch (_) {}

    final s = studentData;
    String? authUid;
    try {
      authUid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {}
    final uid = authUid ?? tenantCtx?.currentUid ?? s?.id ?? '';
    final orgId = tenantCtx?.activeOrgId ?? '';
    final studentName = s?.name.trim().isNotEmpty == true ? s!.name.trim() : 'Student';
    final studentId = s?.id.trim().isNotEmpty == true ? s!.id.trim() : uid;

    final qrPayload = (orgId.isNotEmpty && uid.isNotEmpty)
        ? AttendanceQrService.buildStudentQrPayload(
            orgId: orgId,
            studentUid: uid,
            studentId: studentId,
            studentName: studentName,
          )
        : '';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GlassAppBar(title: 'My Attendance QR'),
      body: GlassBackdrop(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: GlassCard(
                enableBlur: true,
                padding: const EdgeInsets.all(24),
                borderRadius: AppRadius.xxl,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      tenantCtx?.activeOrgName ?? 'Coaching Institute',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    studentName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.text,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Student ID: $studentId',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (qrPayload.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Unable to generate attendance QR. Please ensure you are enrolled in an institute.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.danger),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border, width: 1.5),
                      ),
                      child: QrImageView(
                        data: qrPayload,
                        version: QrVersions.auto,
                        size: 220,
                        backgroundColor: Colors.white,
                      ),
                    ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.qr_code_scanner_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Show this QR code to your Institute Owner or Teacher to mark your attendance.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}
