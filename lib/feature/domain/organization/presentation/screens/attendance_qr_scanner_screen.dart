import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/core/services/attendance_qr_service.dart';
import 'package:test_nest/core/services/attendance_service.dart';
import 'package:test_nest/core/services/tenant_path_resolver.dart';
import 'package:test_nest/core/utils/theme/theme.dart';
import 'package:test_nest/model/batch_model.dart';

class _AttendanceScannerState extends ChangeNotifier {
  List<BatchModel> batches = [];
  BatchModel? selectedBatch;
  bool isLoadingBatches = true;
  bool isProcessingScan = false;
  bool isTorchOn = false;
  String? lastScanMessage;
  bool? lastScanSuccess;
  final List<String> markedNamesThisSession = [];

  void setBatches(List<BatchModel> list, {String? initialBatchId}) {
    batches = list;
    if (initialBatchId != null &&
        list.any((b) => b.id == initialBatchId)) {
      selectedBatch = list.firstWhere((b) => b.id == initialBatchId);
    } else if (list.isNotEmpty) {
      selectedBatch = list.first;
    }
    isLoadingBatches = false;
    notifyListeners();
  }

  void selectBatch(BatchModel? batch) {
    selectedBatch = batch;
    notifyListeners();
  }

  void toggleTorch() {
    isTorchOn = !isTorchOn;
    notifyListeners();
  }

  void setProcessing(bool val) {
    isProcessingScan = val;
    notifyListeners();
  }

  void recordScanOutcome(AttendanceQrScanResult result) {
    lastScanMessage = result.message;
    lastScanSuccess = result.success;
    if (result.success && result.studentName != null) {
      markedNamesThisSession.insert(0, result.studentName!);
    }
    isProcessingScan = false;
    notifyListeners();
  }
}

class AttendanceQrScannerScreen extends StatefulWidget {
  final String? initialBatchId;

  const AttendanceQrScannerScreen({super.key, this.initialBatchId});

  @override
  State<AttendanceQrScannerScreen> createState() =>
      _AttendanceQrScannerScreenState();
}

class _AttendanceQrScannerScreenState extends State<AttendanceQrScannerScreen> {
  final AttendanceQrService _qrService = AttendanceQrService();
  final AttendanceService _attendanceService = AttendanceService();
  final _AttendanceScannerState _state = _AttendanceScannerState();
  late final MobileScannerController _scannerController;

  String _lastRawScanned = '';
  DateTime _lastScanAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _loadBatches();
    }
  }

  @override
  void dispose() {
    _scannerController.dispose();
    _state.dispose();
    super.dispose();
  }

  Future<void> _loadBatches() async {
    ActiveTenantContext? tenantCtx;
    try {
      tenantCtx = context.read<ActiveTenantContext>();
    } catch (_) {}

    final resolver = TenantPathResolver(tenantContext: tenantCtx);
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isTeacher =
        tenantCtx != null && tenantCtx.isInstitute && tenantCtx.isTeacher && !tenantCtx.isAdmin;

    try {
      final batches = await _attendanceService.fetchBatches(
        resolver: resolver,
        filterTeacherUid: isTeacher ? uid : null,
        fallbackTeacherId: uid,
      );
      if (mounted) {
        _state.setBatches(batches, initialBatchId: widget.initialBatchId);
      }
    } catch (_) {
      if (mounted) {
        _state.setBatches(const []);
      }
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_state.isProcessingScan) return;
    final batch = _state.selectedBatch;
    if (batch == null) return;

    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim() ?? '';
      if (raw.isEmpty) continue;

      final now = DateTime.now();
      if (raw == _lastRawScanned &&
          now.difference(_lastScanAt) < const Duration(seconds: 3)) {
        continue;
      }

      _lastRawScanned = raw;
      _lastScanAt = now;
      _state.setProcessing(true);

      ActiveTenantContext? tenantCtx;
      try {
        tenantCtx = context.read<ActiveTenantContext>();
      } catch (_) {}

      final orgId = tenantCtx?.activeOrgId ?? '';
      final user = FirebaseAuth.instance.currentUser;

      final result = await _qrService.markAttendanceFromQr(
        rawQr: raw,
        activeOrgId: orgId,
        batchId: batch.id,
        batchName: batch.name,
        date: now,
        markedByUid: user?.uid ?? '',
        markedByName: user?.displayName ?? (tenantCtx?.isAdmin == true ? 'Owner' : 'Teacher'),
      );

      if (mounted) {
        _state.recordScanOutcome(result);
      }
      break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<_AttendanceScannerState>.value(
      value: _state,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: const Text(
            'Scan Student Attendance QR',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          backgroundColor: const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          actions: [
            Selector<_AttendanceScannerState, bool>(
              selector: (_, s) => s.isTorchOn,
              builder: (_, torchOn, __) => IconButton(
                icon: Icon(
                  torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  color: torchOn ? Colors.amber : Colors.white,
                ),
                onPressed: () async {
                  try {
                    await _scannerController.toggleTorch();
                    _state.toggleTorch();
                  } catch (_) {}
                },
              ),
            ),
          ],
        ),
        body: Consumer<_AttendanceScannerState>(
          builder: (_, s, __) {
            if (s.isLoadingBatches) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.batches.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No assigned batches found for QR attendance.',
                    style: TextStyle(color: Colors.grey.shade300, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            return Column(
              children: [
                Container(
                  color: const Color(0xFF0F172A),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: DropdownButtonFormField<BatchModel>(
                    value: s.selectedBatch,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Active Batch Session',
                      labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                      filled: true,
                      fillColor: const Color(0xFF1E293B),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: s.batches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: s.selectBatch,
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      MobileScanner(
                        controller: _scannerController,
                        onDetect: _onDetect,
                      ),
                      Center(
                        child: Container(
                          width: 240,
                          height: 240,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.primaryLight,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      if (s.isProcessingScan)
                        const Center(child: CircularProgressIndicator()),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (s.lastScanMessage != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: s.lastScanSuccess == true
                                ? AppColors.successSoft
                                : AppColors.dangerSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: s.lastScanSuccess == true
                                  ? const Color(0xFFA7F3D0)
                                  : const Color(0xFFFECACA),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                s.lastScanSuccess == true
                                    ? Icons.check_circle_rounded
                                    : Icons.error_outline_rounded,
                                color: s.lastScanSuccess == true
                                    ? AppColors.success
                                    : AppColors.danger,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  s.lastScanMessage!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: s.lastScanSuccess == true
                                        ? const Color(0xFF065F46)
                                        : const Color(0xFF991B1B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Text(
                        'Marked This Session (${s.markedNamesThisSession.length})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      if (s.markedNamesThisSession.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            'Point camera at a student\'s Attendance QR code.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: s.markedNamesThisSession
                                .take(8)
                                .map(
                                  (name) => Chip(
                                    label: Text(
                                      name,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    backgroundColor: AppColors.successSoft,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
