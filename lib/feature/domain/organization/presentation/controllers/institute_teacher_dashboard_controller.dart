import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/core/services/batch_and_join_code_service.dart';
import 'package:test_nest/model/batch_model.dart';
import 'package:test_nest/model/batch_student_model.dart';
import 'package:test_nest/model/exam_model.dart';
import 'package:test_nest/model/notice_model.dart';
import 'package:test_nest/model/organization_model.dart';
import 'package:test_nest/routes/app_routes.dart';

class TeacherAssignedStudent {
  final String studentUid;
  final String studentName;
  final String studentEmail;
  final String studentPhone;
  final List<String> batchIds;
  final List<String> batchNames;
  final String status;
  final DateTime? enrolledAt;

  const TeacherAssignedStudent({
    required this.studentUid,
    required this.studentName,
    required this.studentEmail,
    this.studentPhone = '',
    required this.batchIds,
    required this.batchNames,
    this.status = 'active',
    this.enrolledAt,
  });

  bool matchesSearch(String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return studentName.toLowerCase().contains(q) ||
        studentEmail.toLowerCase().contains(q) ||
        studentPhone.toLowerCase().contains(q);
  }
}

class InstituteTeacherDashboardController extends ChangeNotifier {
  final ActiveTenantContext tenantContext;
  final String teacherUid;
  final FirebaseFirestore? _explicitFirestore;

  InstituteTeacherDashboardController({
    ActiveTenantContext? tenantContext,
    String? teacherUid,
    FirebaseFirestore? firestore,
    bool autoListen = true,
  }) : tenantContext = tenantContext ?? ActiveTenantContext(),
       teacherUid = teacherUid ?? '',
       _explicitFirestore = firestore {
    if (autoListen) {
      initListeners();
    }
  }

  FirebaseFirestore get _firestore =>
      _explicitFirestore ?? FirebaseFirestore.instance;

  int _currentTabIndex = 0;
  bool _isLoading = true;
  String? _errorMessage;

  List<BatchModel> _batches = [];
  List<BatchModel> _allInstituteBatches = [];
  Set<String> _teacherAssignedBatchIds = {};
  final Map<String, List<BatchStudentModel>> _batchStudentsMap = {};
  List<TeacherAssignedStudent> _instituteStudents = [];
  List<ExamModel> _exams = [];
  List<NoticeModel> _notices = [];
  Set<String> _readNoticeIds = {};

  String _studentSearchQuery = '';
  String _studentBatchFilter = 'all';
  String _batchSearchQuery = '';
  String _examSearchQuery = '';
  String _examStatusFilter = 'all';

  StreamSubscription? _teacherMemberSub;
  StreamSubscription? _batchSub;
  StreamSubscription? _studentSub;
  final Map<String, StreamSubscription> _batchStudentSubs = {};
  StreamSubscription? _examSub;
  StreamSubscription? _noticeSub;

  // ── Getters ─────────────────────────────────────────────────────────────
  int get currentTabIndex => _currentTabIndex;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<BatchModel> get batches => List.unmodifiable(_batches);
  List<ExamModel> get exams => List.unmodifiable(_exams);
  List<NoticeModel> get notices => List.unmodifiable(_notices);
  int get unreadNoticeCount =>
      _notices.where((n) => !_readNoticeIds.contains(n.id)).length;
  bool get hasUnreadNotices => unreadNoticeCount > 0;

  void _loadReadNotices(String uid) {
    if (uid.isEmpty) return;
    SharedPreferences.getInstance().then((prefs) {
      final list = prefs.getStringList('read_notices_$uid') ?? [];
      _readNoticeIds = list.toSet();
      notifyListeners();
    }).catchError((_) {});
  }

  void markAllNoticesAsRead() {
    if (_notices.isEmpty) return;
    _readNoticeIds.addAll(_notices.map((n) => n.id));
    notifyListeners();
    final uid = effectiveTeacherUid;
    if (uid.isNotEmpty) {
      SharedPreferences.getInstance().then((prefs) {
        prefs.setStringList('read_notices_$uid', _readNoticeIds.toList());
      }).catchError((_) {});
    }
  }

  String get studentSearchQuery => _studentSearchQuery;
  String get studentBatchFilter => _studentBatchFilter;
  String get batchSearchQuery => _batchSearchQuery;
  String get examSearchQuery => _examSearchQuery;
  String get examStatusFilter => _examStatusFilter;

  String get orgId => tenantContext.activeOrgId;
  String get orgName => tenantContext.activeOrgName;
  String get effectiveTeacherUid =>
      teacherUid.isNotEmpty ? teacherUid : (tenantContext.currentUid ?? '');

  int get assignedBatchesCount => _batches.length;
  int get activeExamsCount =>
      _exams.where((e) => e.status.toLowerCase() == 'active').length;

  List<BatchModel> get todayScheduledBatches => _batches
      .where((b) => b.schedule != null && b.schedule!.trim().isNotEmpty)
      .toList();

  /// Returns deduplicated students across the entire institute directory.
  /// All active Teachers can see all students in their organization, regardless of batch assignment.
  List<TeacherAssignedStudent> get deduplicatedStudents {
    final map = <String, TeacherAssignedStudent>{};

    // 1. First populate all institute students
    for (final s in _instituteStudents) {
      final batchNames = <String>[];
      for (final bid in s.batchIds) {
        final bObj = _allInstituteBatches.where((b) => b.id == bid).firstOrNull;
        if (bObj != null) batchNames.add(bObj.name);
      }
      map[s.studentUid] = TeacherAssignedStudent(
        studentUid: s.studentUid,
        studentName: s.studentName,
        studentEmail: s.studentEmail,
        studentPhone: s.studentPhone,
        batchIds: s.batchIds,
        batchNames: batchNames.isNotEmpty ? batchNames : s.batchNames,
        status: s.status,
        enrolledAt: s.enrolledAt,
      );
    }

    // 2. Incorporate batch students from batches/{bid}/students
    for (final entry in _batchStudentsMap.entries) {
      final batchId = entry.key;
      final studentList = entry.value;
      final batchObj = _allInstituteBatches.firstWhere(
        (b) => b.id == batchId,
        orElse: () => BatchModel(
          id: batchId,
          name: batchId,
          activeJoinCode: '',
          teacherId: '',
        ),
      );

      for (final s in studentList) {
        if (!s.isActive) continue;
        final uid = s.studentUid;

        if (map.containsKey(uid)) {
          final existing = map[uid]!;
          final updatedBatchIds = List<String>.from(existing.batchIds)
            ..removeWhere((id) => id.isEmpty);
          final updatedBatchNames = List<String>.from(existing.batchNames)
            ..remove('Unassigned');

          if (!updatedBatchIds.contains(batchId)) {
            updatedBatchIds.add(batchId);
            updatedBatchNames.add(batchObj.name);
          }

          map[uid] = TeacherAssignedStudent(
            studentUid: existing.studentUid,
            studentName: existing.studentName.isNotEmpty
                ? existing.studentName
                : s.studentName,
            studentEmail: existing.studentEmail.isNotEmpty
                ? existing.studentEmail
                : s.studentEmail,
            studentPhone: existing.studentPhone.isNotEmpty
                ? existing.studentPhone
                : (s.studentPhone ?? ''),
            batchIds: updatedBatchIds,
            batchNames: updatedBatchNames.isNotEmpty
                ? updatedBatchNames
                : ['Unassigned'],
            status: existing.status,
            enrolledAt: existing.enrolledAt ?? s.enrolledAt,
          );
        } else {
          map[uid] = TeacherAssignedStudent(
            studentUid: s.studentUid,
            studentName: s.studentName,
            studentEmail: s.studentEmail,
            studentPhone: s.studentPhone ?? '',
            batchIds: [batchId],
            batchNames: [batchObj.name],
            status: s.status,
            enrolledAt: s.enrolledAt,
          );
        }
      }
    }

    final list = map.values.toList();
    list.sort(
      (a, b) =>
          a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase()),
    );
    return list;
  }

  int get assignedStudentsCount => deduplicatedStudents.length;

  List<TeacherAssignedStudent> get filteredStudents {
    var list = deduplicatedStudents;

    if (_studentBatchFilter != 'all') {
      list = list
          .where((s) => s.batchIds.contains(_studentBatchFilter))
          .toList();
    }

    if (_studentSearchQuery.trim().isNotEmpty) {
      list = list
          .where((s) => s.matchesSearch(_studentSearchQuery.trim()))
          .toList();
    }

    return list;
  }

  List<BatchModel> get filteredBatches {
    if (_batchSearchQuery.trim().isEmpty) return _batches;
    final q = _batchSearchQuery.trim().toLowerCase();
    return _batches
        .where(
          (b) =>
              b.name.toLowerCase().contains(q) ||
              (b.subject != null && b.subject!.toLowerCase().contains(q)),
        )
        .toList();
  }

  List<ExamModel> get filteredExams {
    var list = _exams;

    if (_examStatusFilter != 'all') {
      list = list
          .where(
            (e) => e.status.toLowerCase() == _examStatusFilter.toLowerCase(),
          )
          .toList();
    }

    if (_examSearchQuery.trim().isNotEmpty) {
      final q = _examSearchQuery.trim().toLowerCase();
      list = list
          .where(
            (e) =>
                e.examName.toLowerCase().contains(q) ||
                e.examId.toLowerCase().contains(q),
          )
          .toList();
    }

    return list;
  }

  // ── Mutators ─────────────────────────────────────────────────────────────
  void switchTab(int index) {
    if (_currentTabIndex != index) {
      _currentTabIndex = index;
      notifyListeners();
    }
  }

  void setStudentSearchQuery(String query) {
    _studentSearchQuery = query;
    notifyListeners();
  }

  void setStudentBatchFilter(String batchId) {
    _studentBatchFilter = batchId;
    notifyListeners();
  }

  void setBatchSearchQuery(String query) {
    _batchSearchQuery = query;
    notifyListeners();
  }

  void setExamSearchQuery(String query) {
    _examSearchQuery = query;
    notifyListeners();
  }

  void setExamStatusFilter(String filter) {
    _examStatusFilter = filter;
    notifyListeners();
  }

  // ── Listener Initialization ──────────────────────────────────────────────
  void initListeners() {
    _cancelSubscriptions();

    final currentOrgId = orgId;
    final currentTeacherUid = effectiveTeacherUid;

    if (currentOrgId.isEmpty ||
        !tenantContext.isInstitute ||
        currentTeacherUid.isEmpty) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _loadReadNotices(currentTeacherUid);
    notifyListeners();

    try {
      // 1. Listen to teacher's membership document for assignedBatchIds
      _teacherMemberSub = _firestore
          .collection('organizations')
          .doc(currentOrgId)
          .collection('members')
          .doc(currentTeacherUid)
          .snapshots()
          .listen((memberDoc) async {
            if (!memberDoc.exists) {
              await _handleRevokedSession(
                'Your teacher membership was removed by the Institute Owner.',
              );
              return;
            }
            final data = memberDoc.data() ?? {};
            final memberStatus =
                (data['status'] ?? 'active').toString().trim().toLowerCase();
            if (memberStatus == 'suspended' || memberStatus == 'blocked') {
              await _handleRevokedSession(
                'Your teacher account has been blocked by the Institute Owner.',
              );
              return;
            }
            if (data['assignedBatchIds'] is List) {
              _teacherAssignedBatchIds = (data['assignedBatchIds'] as List)
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toSet();
              _filterAssignedBatches();
            }
          }, onError: (_) {});

      // 2. Stream batches for this institute and filter strictly to assigned batches
      _batchSub = _firestore
          .collection('organizations')
          .doc(currentOrgId)
          .collection('batches')
          .snapshots()
          .listen(
            (snapshot) {
              _allInstituteBatches = snapshot.docs
                  .map((doc) => BatchModel.fromJson(doc.data(), docId: doc.id))
                  .where((b) => !b.isArchived)
                  .toList();

              _filterAssignedBatches();
            },
            onError: (e) {
              _errorMessage = 'Failed to load batches: $e';
              _isLoading = false;
              notifyListeners();
            },
          );

      // 3. Stream exams for this institute (filtered to assigned batches or teacher-created)
      _examSub = _firestore
          .collection('organizations')
          .doc(currentOrgId)
          .collection('exams')
          .orderBy('exam_id', descending: true)
          .snapshots()
          .listen((snapshot) {
            final allExams = snapshot.docs
                .map((d) => ExamModel.fromJson(d.data()))
                .toList();

            // Only keep exams matching assigned batches or created by this teacher
            final assignedBatchNamesAndIds = <String>{};
            for (final b in _batches) {
              assignedBatchNamesAndIds.add(b.id);
              assignedBatchNamesAndIds.add(b.name.trim().toLowerCase());
            }
            _exams = allExams.where((exam) {
              if (exam.teacherId == currentTeacherUid) return true;
              final b = exam.batch.trim().toLowerCase();
              return assignedBatchNamesAndIds.contains(b) ||
                  assignedBatchNamesAndIds.contains(exam.batch.trim());
            }).toList();

            notifyListeners();
          }, onError: (_) {});

      // 3. Stream notices for this institute (memory sorted to prevent index requirements)
      _noticeSub = _firestore
          .collection('organizations')
          .doc(currentOrgId)
          .collection('notices')
          .where('status', isEqualTo: 'published')
          .snapshots()
          .listen((snapshot) {
            final list = snapshot.docs
                .map((d) => NoticeModel.fromMap(d.data(), d.id))
                .toList();
            list.sort((a, b) {
              final dateA = a.publishedAt ?? a.createdAt;
              final dateB = b.publishedAt ?? b.createdAt;
              return dateB.compareTo(dateA);
            });
            _notices = list;
            notifyListeners();
          }, onError: (_) {});
      // 4. Stream institute-wide students (all active teachers can see all students in their organization)
      _studentSub = _firestore
          .collection('organizations')
          .doc(currentOrgId)
          .collection('members')
          .where('role', isEqualTo: 'student')
          .snapshots()
          .listen((snapshot) {
            _instituteStudents = snapshot.docs
                .map((d) => OrganizationMemberModel.fromMap(d.data(), d.id))
                .where((m) => m.isActive)
                .map((m) => TeacherAssignedStudent(
                      studentUid: m.uid,
                      studentName: m.name,
                      studentEmail: m.email,
                      studentPhone: m.phone ?? '',
                      batchIds: m.batchIds,
                      batchNames: m.batchIds.isEmpty ? ['Unassigned'] : m.batchIds,
                      status: m.status,
                      enrolledAt: m.joinedAt,
                    ))
                .toList();
            notifyListeners();
          }, onError: (_) {});
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  void _updateBatchStudentSubscriptions(
    String currentOrgId,
    List<BatchModel> currentBatches,
  ) {
    final activeBatchIds = currentBatches.map((b) => b.id).toSet();

    // Cancel subscriptions for batches no longer assigned
    final removedBatchIds = _batchStudentSubs.keys
        .where((bid) => !activeBatchIds.contains(bid))
        .toList();

    for (final bid in removedBatchIds) {
      _batchStudentSubs[bid]?.cancel();
      _batchStudentSubs.remove(bid);
      _batchStudentsMap.remove(bid);
    }

    // Add subscriptions for newly assigned batches
    for (final batch in currentBatches) {
      final bid = batch.id;
      if (_batchStudentSubs.containsKey(bid)) continue;

      _batchStudentSubs[bid] = _firestore
          .collection('organizations')
          .doc(currentOrgId)
          .collection('batches')
          .doc(bid)
          .collection('students')
          .snapshots()
          .listen((snapshot) {
            final students = snapshot.docs
                .map((d) => BatchStudentModel.fromJson(d.data(), docId: d.id))
                .toList();

            _batchStudentsMap[bid] = students;
            notifyListeners();
          }, onError: (_) {});
    }
  }

  void _filterAssignedBatches() {
    final currentTeacherUid = effectiveTeacherUid;
    _batches = _allInstituteBatches.where((b) {
      final isAssigned = b.assignedTeacherIds.contains(currentTeacherUid) ||
          b.teacherId == currentTeacherUid ||
          _teacherAssignedBatchIds.contains(b.id);
      return isAssigned;
    }).toList();

    _updateBatchStudentSubscriptions(orgId, _batches);
    _isLoading = false;
    notifyListeners();

    // Ensure joinCodes index is up-to-date for assigned batches
    for (final b in _batches) {
      if (b.isArchived) continue;
      final code = b.activeJoinCode.isNotEmpty
          ? b.activeJoinCode
          : BatchAndJoinCodeService.generateJoiningCode();

      final joinData = {
        'code': code,
        'teacher_id': b.teacherId.isNotEmpty ? b.teacherId : currentTeacherUid,
        'teacher_name': orgName.isNotEmpty ? orgName : 'Teacher',
        'batch_id': b.id,
        'batch_name': b.name,
        'org_id': orgId,
        'is_active': true,
        'created_at': FieldValue.serverTimestamp(),
      };
      _firestore.collection('joinCodes').doc(code).set(joinData, SetOptions(merge: true)).catchError((_) {});
      _firestore.collection('joinCodes').doc(b.id).set(joinData, SetOptions(merge: true)).catchError((_) {});
      _firestore.collection('joinCodes').doc(b.id.toLowerCase()).set(joinData, SetOptions(merge: true)).catchError((_) {});
    }
  }

  Future<void> _handleRevokedSession(String message) async {
    _cancelSubscriptions();
    _errorMessage = message;
    notifyListeners();
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLogined', false);
      await prefs.remove('role');
      await prefs.remove('teacherData');
    } catch (_) {}
    tenantContext.clear();
    if (Get.currentRoute != AppRoutes.login) {
      Get.offAllNamed(AppRoutes.login);
      Get.snackbar(
        'Access Revoked',
        message,
        backgroundColor: Colors.red.shade700,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
      );
    }
  }

  void _cancelSubscriptions() {
    _teacherMemberSub?.cancel();
    _teacherMemberSub = null;
    _teacherAssignedBatchIds.clear();

    _batchSub?.cancel();
    _batchSub = null;
    _allInstituteBatches.clear();
    _batches.clear();

    _studentSub?.cancel();
    _studentSub = null;
    _instituteStudents.clear();

    for (final sub in _batchStudentSubs.values) {
      sub.cancel();
    }
    _batchStudentSubs.clear();
    _batchStudentsMap.clear();

    _examSub?.cancel();
    _examSub = null;

    _noticeSub?.cancel();
    _noticeSub = null;
  }

  @override
  void dispose() {
    _cancelSubscriptions();
    super.dispose();
  }
}
