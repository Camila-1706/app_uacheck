import 'package:app_uacheck_1/presentation/screens/auth/login_screen.dart';
import 'package:app_uacheck_1/presentation/screens/auth/register_screen.dart';
import 'package:app_uacheck_1/presentation/screens/auth/welcome_screen.dart';
import 'package:app_uacheck_1/presentation/screens/home/home_student_screen.dart';
import 'package:app_uacheck_1/presentation/screens/home/home_teacher_screen.dart';
import 'package:app_uacheck_1/presentation/screens/profile/profile_teacher_screen.dart';
import 'package:app_uacheck_1/presentation/screens/student/scan_qr_screen.dart';
import 'package:app_uacheck_1/presentation/screens/student/student_courses_screen.dart';
import 'package:app_uacheck_1/presentation/screens/student/student_history_screen.dart';
import 'package:app_uacheck_1/presentation/screens/profile/profile_student_screen.dart';
import 'package:app_uacheck_1/presentation/screens/teacher/add_course_screen.dart';
import 'package:app_uacheck_1/presentation/screens/teacher/course_detail_screen.dart';
import 'package:app_uacheck_1/presentation/screens/teacher/course_stats_screen.dart';
import 'package:app_uacheck_1/presentation/screens/teacher/generate_qr_screen.dart';
import 'package:app_uacheck_1/presentation/screens/teacher/live_session_screen.dart';
import 'package:app_uacheck_1/presentation/screens/teacher/student_list_screen.dart';
import 'package:app_uacheck_1/presentation/screens/teacher/teacher_courses_screen.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';

import '../../presentation/screens/auth/splash_screen.dart';
import '../../presentation/screens/auth/verify_email_screen.dart';

import 'package:go_router/go_router.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';

import '../../presentation/screens/auth/forgot_password_screen.dart';
import '../../presentation/screens/student/student_card_screen.dart';
import '../../presentation/screens/teacher/teacher_calendar_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);

  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final user = authState.user;
      final location = state.matchedLocation;

      if (location == '/splash') {
        if (authState.loading) return null;
        if (user == null) return '/welcome';
        return user.isTeacher ? '/teacher/home' : '/student/home';
      }

      const publicRoutes = [
        '/welcome',
        '/login',
        '/register',
        '/forgot-password',
        '/verify-email',
      ];
      final isPublic = publicRoutes.contains(location);

      if (user == null) return isPublic ? null : '/welcome';

      if (isPublic) {
        return user.isTeacher ? '/teacher/home' : '/student/home';
      }

      if (user.isTeacher && location.startsWith('/student')) {
        return '/teacher/home';
      }
      if (!user.isTeacher && location.startsWith('/teacher')) {
        return '/student/home';
      }

      return null;
    },
    routes: [
      //AUTH
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) =>
            VerifyEmailScreen(email: state.uri.queryParameters['email'] ?? ''),
      ),
      //DOCENTE
      GoRoute(
        path: '/teacher/home',
        builder: (context, state) => const HomeTeacherScreen(),
      ),
      GoRoute(
        path: '/teacher/courses',
        builder: (context, state) => const TeacherCoursesScreen(),
      ),
      GoRoute(
        path: '/teacher/calendar',
        builder: (context, state) => const TeacherCalendarScreen(),
      ),
      GoRoute(
        path: '/teacher/add-course',
        builder: (context, state) => const AddCourseScreen(),
      ),
      GoRoute(
        path: '/teacher/course/:courseId',
        builder: (context, state) =>
            CourseDetailScreen(courseId: state.pathParameters['courseId']!),
      ),

      GoRoute(
        path: '/teacher/session/:sessionId/qr',
        builder: (context, state) =>
            GenerateQrScreen(sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: '/teacher/session/:sessionId/scan',
        builder: (context, state) =>
            LiveSessionScreen(sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: '/teacher/course/:courseId/edit',
        // La materia llega en extra desde el detalle
        builder: (context, state) =>
            AddCourseScreen(courseToEdit: state.extra as Course?),
      ),
      GoRoute(
        path: '/teacher/course/:courseId/students',
        builder: (context, state) =>
            StudentListScreen(courseId: state.pathParameters['courseId']!),
      ),
      GoRoute(
        path: '/teacher/stats',
        builder: (context, state) => CourseStatsScreen(
          initialCourseId: state.uri.queryParameters['courseId'],
        ),
      ),
      GoRoute(
        path: '/teacher/profile',
        builder: (context, state) => const ProfileTeacherScreen(),
      ),

      //ESTUDIANTE
      GoRoute(
        path: '/student/home',
        builder: (context, state) => const HomeStudentScreen(),
      ),
      GoRoute(
        path: '/student/courses',
        builder: (context, state) => const StudentCoursesScreen(),
      ),
      GoRoute(
        path: '/student/scan-qr',
        builder: (context, state) => const ScanQrScreen(),
      ),
      GoRoute(
        path: '/student/history',
        builder: (context, state) => const StudentHistoryScreen(),
      ),
      GoRoute(
        path: '/student/profile',
        builder: (context, state) => const ProfileStudentScreen(),
      ),
      GoRoute(
        path: '/student/card',
        builder: (context, state) => const StudentCardScreen(),
      ),
    ],
  );
});
