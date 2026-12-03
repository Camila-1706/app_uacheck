import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/user.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// Muestra con qué rol se está entrando y deja volver a elegirlo
class SelectedRoleBar extends ConsumerWidget {
  const SelectedRoleBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedRole = ref.watch(selectedRoleProvider);
    final roleText = selectedRole == UserRole.teacher
        ? 'DOCENTE'
        : 'ESTUDIANTE';

    return Row(
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.successSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'PERFIL $roleText',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
        const Spacer(),
        TextButton.icon(
          // go y no pop: deja limpia la pila de pantallas
          onPressed: () => context.go('/welcome'),
          icon: const Icon(Icons.swap_horiz, size: 18),
          label: const Text('Cambiar rol'),
        ),
      ],
    );
  }
}
