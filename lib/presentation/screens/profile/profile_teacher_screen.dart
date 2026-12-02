import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/screens/profile/profile_dialogs.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_bottom_navigation.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_profile_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/helpers/cache_helper.dart';

class ProfileTeacherScreen extends ConsumerWidget {
  const ProfileTeacherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final courses = ref
        .watch(teacherCoursesProvider)
        .maybeWhen(data: (list) => list, orElse: () => <Course>[]);

    var totalStudents = 0;
    var weeklyClasses = 0;
    for (final course in courses) {
      totalStudents += course.studentsCount;
      weeklyClasses += course.days.length;
    }

    final roleLabel = user.program.isEmpty
        ? 'DOCENTE'
        : 'DOCENTE · ${user.program.toUpperCase()}';

    return Scaffold(
      appBar: const CustomAppBar(title: 'Mi perfil'),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                const Text(
                  'Cuenta Docente',
                  textAlign: TextAlign.left,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 42,
                        backgroundColor: AppColors.successSoft,
                        child: Icon(Icons.person, size: 40),
                      ),
                      Text(
                        user.fullName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        user.email,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(8.0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15.0),
                          color: AppColors.successSoft,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.school_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            Text(
                              roleLabel,
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 32, color: AppColors.border),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          General(
                            valor: courses.length,
                            descricpion: 'Materias',
                          ),
                          General(
                            valor: totalStudents,
                            descricpion: 'Estudiantes',
                          ),
                          General(
                            valor: weeklyClasses,
                            descricpion: 'Clases/sem',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                                CustomProfileSettings(
                  isDarkMode: ref.watch(darkModeProvider),
                  onDarkModeChanged: (value) =>
                      ref.read(darkModeProvider.notifier).setDarkMode(value),
                  cacheSizeText: ref
                      .watch(cacheSizeProvider)
                      .maybeWhen(
                        data: (bytes) => CacheHelper.formatSize(bytes),
                        orElse: () => 'Calculando...',
                      ),
                  onClearCache: () =>
                      ProfileDialogs.showClearCacheDialog(context, ref),
                  onHelp: () => ProfileDialogs.showHelpSheet(context),
                  onLogout: () => ProfileDialogs.showLogoutDialog(context),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavigation(
        indexActual: 3,
        isTeacher: true,
      ),
    );
  }
}

class General extends StatelessWidget {
  final int valor;
  final String descricpion;

  const General({super.key, required this.valor, required this.descricpion});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$valor',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        Text(
          descricpion,
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
