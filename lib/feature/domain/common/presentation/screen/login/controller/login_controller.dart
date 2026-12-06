import 'dart:developer';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/feature/auth/loginFeatureStudents/student_login_feature.dart';
import 'package:test_nest/feature/auth/loginFeatureTeacher/teacher_login_feature.dart';
import 'package:test_nest/feature/domain/common/presentation/widget/custom_Snackbar.dart';
import 'package:test_nest/feature/domain/teacher/data/models/teacher_data_model.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/allStudents/controller/student_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/CreateExam/controller/create_exam_controller.dart';
import 'package:test_nest/feature/domain/teacher/presentation/screens/exams/controller/teacher_exam_controller.dart';
import 'package:test_nest/main.dart';
import 'package:test_nest/feature/domain/student/data/models/student_data_model.dart';
import 'package:test_nest/routes/app_routes.dart';

class LoginController extends ChangeNotifier {
  TextEditingController teacherId = TextEditingController();
  TextEditingController id = TextEditingController();
  TextEditingController password = TextEditingController();

  String _portal = 'teacher'; // 'owner', 'teacher', 'student'
  String get portal => _portal;

  bool get isOwnerLogin => _portal == 'owner';
  bool get isTeacherLogin => _portal == 'teacher';
  bool get isStudentLogin => _portal == 'student';

  set isStudentLogin(bool val) {
    _portal = val ? 'student' : 'teacher';
    notifyListeners();
  }

  bool useLegacyStudentLogin = false;
  bool obscurePassword = true;
  bool ispressed = false;

  void toggleLegacyStudentLogin() {
    useLegacyStudentLogin = !useLegacyStudentLogin;
    notifyListeners();
  }

  // ------------- for main
  bool isLogined = false;
  String role = "";

  LoginController({bool initialIsLogined = false, String initialRole = ""})
    : isLogined = initialIsLogined,
      role = initialRole;

  void setPortal(String p) {
    if (p == 'owner' || p == 'teacher' || p == 'student') {
      _portal = p;
      id.clear();
      password.clear();
      teacherId.clear();
      notifyListeners();
    }
  }

  void changeLoginToOwner() {
    _portal = 'owner';
    id.clear();
    password.clear();
    teacherId.clear();
    notifyListeners();
  }

  void changeLoginToStudent() {
    _portal = 'student';
    id.clear();
    password.clear();
    teacherId.clear();
    notifyListeners();
  }

  void changeLoginToTeacher() {
    _portal = 'teacher';
    id.clear();
    password.clear();
    teacherId.clear();
    notifyListeners();
  }

  void changeLoginState(bool isLogin, String rolee) {
    isLogined = isLogin;
    role = rolee;
    notifyListeners();
  }

  // ---------------- toggel show password
  void toggelLoginButton() {
    ispressed = !ispressed;
    notifyListeners();
  }

  // ---------------- toggel show password
  void toggeFields() {
    isStudentLogin = !isStudentLogin;
    notifyListeners();
  }

  // ---------------- toggel show password
  void toggelObscurePassword() {
    obscurePassword = !obscurePassword;
    notifyListeners();
  }

  // ----------- field validation
  String? fieldeValidation(String? value) {
    if (value == null || value.isEmpty) {
      return "Please fill the feild before login";
    } else {
      return null;
    }
  }

  // -------------- login function
  Future<void> login(BuildContext context) async {
    if (ispressed) return;
    ispressed = true;
    notifyListeners();

    try {
      final userId = id.text.trim();
      final userpassword = password.text.trim();

      if (!isStudentLogin) {
        // Teacher login via Firebase Auth
        final result = await TeacherLoginFeature.teacherlogin(
          userId,
          userpassword,
        );
        if (!context.mounted) return;

        if (result == 200) {
          await saveTeacherSession();
          if (context.mounted) {
            try {
              final tenantCtx = context.read<ActiveTenantContext>();
              final uid =
                  FirebaseAuth.instance.currentUser?.uid ??
                  teacherData?.id ??
                  '';
              await tenantCtx.init(
                uid,
                fallbackName: teacherData?.name,
                fallbackEmail: teacherData?.email,
              );

              // Check if teacher is suspended
              if (tenantCtx.isTeacher && tenantCtx.isSuspended) {
                await FirebaseAuth.instance.signOut();
                tenantCtx.clear();
                isLogined = false;
                ispressed = false;
                notifyListeners();
                customSnackbar(
                  context: context,
                  message:
                      "Your teacher account has been suspended by the Institute Owner. Please contact your administrator.",
                  color: Colors.red,
                  ico: Icons.block_rounded,
                );
                return;
              }

              if (tenantCtx.isAdmin && tenantCtx.isInstitute) {
                role = "owner";
              } else if (tenantCtx.isTeacher && tenantCtx.isInstitute) {
                role = "teacher";
              } else if (tenantCtx.isStudent) {
                role = "student";
              } else {
                role = "teacher";
              }
            } catch (e) {
              log('Failed to init tenant context on login: $e');
            }
          }
          isLogined = true;
          ispressed = false;
          notifyListeners();
          customSnackbar(
            context: context,
            message: "Login successful",
            color: Colors.green,
            ico: Icons.login,
          );
          Get.offAllNamed(AppRoutes.teacherDashboard);
          return;
        } else if (result == 404) {
          customSnackbar(
            context: context,
            message: "Invalid email or password",
            color: Colors.red,
            ico: Icons.error,
          );
        } else {
          customSnackbar(
            context: context,
            message: "Something went wrong, please try again later",
            color: Colors.orange,
            ico: Icons.info,
          );
        }
      } else {
        // Student login via Firebase Authentication (Email and Password only)
        final res = await StudentLoginFeature.studentEmailLogin(
          userId,
          userpassword,
        );
        if (!context.mounted) return;

        final status = res['status'] as int;
        if (status == 200) {
          final state = res['state'] as String;
          ispressed = false;
          notifyListeners();

          if (state == 'approved') {
            if (context.mounted) {
              try {
                final tenantCtx = context.read<ActiveTenantContext>();
                final sUid =
                    FirebaseAuth.instance.currentUser?.uid ??
                    studentData?.id ??
                    '';
                if (sUid.isNotEmpty) {
                  await tenantCtx.init(
                    sUid,
                    fallbackName: studentData?.name,
                    fallbackEmail: FirebaseAuth.instance.currentUser?.email,
                  );
                  if (tenantCtx.isSuspended && context.mounted) {
                    await FirebaseAuth.instance.signOut();
                    tenantCtx.clear();
                    isLogined = false;
                    ispressed = false;
                    notifyListeners();
                    customSnackbar(
                      context: context,
                      message:
                          "Your student account has been blocked by the Institute Owner. Please contact your administrator.",
                      color: Colors.red,
                      ico: Icons.block_rounded,
                    );
                    return;
                  }
                }
              } catch (e) {
                log('Failed to init tenant context on student login: $e');
              }
            }
            isLogined = true;
            role = "student";
            notifyListeners();
            customSnackbar(
              context: context,
              message: "Welcome back!",
              color: Colors.green,
              ico: Icons.login,
            );
            Get.offAllNamed(AppRoutes.studentDashboard);
          } else if (state == 'pending') {
            Get.offAllNamed(
              AppRoutes.studentRequestSent,
              arguments: {
                'batchName': res['batchName'] ?? 'Your Batch',
                'teacherName': res['teacherName'] ?? 'Your Teacher',
              },
            );
          } else {
            // 'needs_join'
            Get.offAllNamed(AppRoutes.studentJoinTeacher);
          }
          return;
        } else if (status == 404) {
          customSnackbar(
            context: context,
            message: res['message'] ?? "Invalid email or password",
            color: Colors.red,
            ico: Icons.error,
          );
        } else {
          customSnackbar(
            context: context,
            message: res['message'] ?? "Login failed. Please try again.",
            color: Colors.red,
            ico: Icons.error,
          );
        }
      }
    } catch (e) {
      log("Login exception: $e");
      if (context.mounted) {
        customSnackbar(
          context: context,
          message: "Something went wrong, please try again later",
          color: Colors.red,
          ico: Icons.error,
        );
      }
    } finally {
      if (ispressed) {
        ispressed = false;
        notifyListeners();
      }
    }
  }

  // -------------- logout function
  Future<void> logout(BuildContext context) async {
    isLogined = false;
    role = "";
    teacherData = null;
    studentData = null;

    id.clear();
    password.clear();
    teacherId.clear();
    isStudentLogin = false;
    ispressed = false;

    // Sign out from Firebase Auth (for teacher accounts)
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}

    // Reset shared controllers if mounted
    try {
      if (context.mounted) {
        context.read<ActiveTenantContext>().clear();
        context.read<StudentController>().reset();
        context.read<TeacherExamController>().clearSearch();
        context.read<CreateExamController>().clearAll();
      }
    } catch (_) {}

    await pref.clear();

    Get.offAllNamed(AppRoutes.login);

    notifyListeners();
  }
}

// ------------- save session data (teacher) — no password stored
Future<void> saveTeacherSession() async {
  await pref.setString("role", "teacher");
  await pref.setBool("isLogined", true);
  if (teacherData != null) {
    await pref.setString("id", teacherData!.id);
  }
}

// ------------- save session data (student) — no password stored
Future<void> saveStudentSession(String teacherid, String userId) async {
  await pref.setString("teacherId", teacherid);
  await pref.setString("id", userId);
  await pref.setString("role", "student");
  await pref.setBool("isLogined", true);
}
