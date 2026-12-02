import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:flutter/material.dart';

// Foto redonda del usuario; si no tiene foto muestra un ícono de persona
class UserPhoto extends StatelessWidget {
  final String photoUrl;
  final double radius;
  final VoidCallback?
  onTap; // si no es null, muestra la camarita para cambiarla

  const UserPhoto({
    super.key,
    required this.photoUrl,
    this.radius = 42,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          CircleAvatar(
            radius: radius,
            backgroundColor: AppColors.successSoft,
            backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
            child: hasPhoto
                ? null
                : Icon(Icons.person, size: radius, color: AppColors.primary),
          ),
          if (onTap != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: CircleAvatar(
                radius: radius * 0.3,
                backgroundColor: AppColors.primary,
                child: Icon(
                  Icons.camera_alt,
                  size: radius * 0.3,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
