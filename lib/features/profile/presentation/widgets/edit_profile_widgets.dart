import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_motion.dart';
import '../../domain/repositories/profile_photo_repository.dart';
import '../bloc/profile_identity_bloc.dart';

/// The large avatar on Edit profile, with a camera badge. Tapping it offers
/// to take, choose, or remove a photo.
class EditableProfileAvatar extends StatelessWidget {
  const EditableProfileAvatar({
    super.key,
    required this.photo,
    required this.busy,
    required this.onTap,
  });

  final Uint8List? photo;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final size = v(120);
    return Semantics(
      button: true,
      label: photo == null ? 'Add a profile photo' : 'Change profile photo',
      excludeSemantics: true,
      child: AppPressable(
        child: GestureDetector(
          onTap: busy ? null : onTap,
          child: SizedBox(
            width: size + v(8),
            height: size + v(8),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AppAvatar(size: size, photo: photo, borderWidth: 2),
                if (busy)
                  SizedBox.square(
                    dimension: size,
                    child: const CircularProgressIndicator(
                      color: AppColors.green,
                    ),
                  ),
                Positioned(
                  right: v(2),
                  bottom: v(2),
                  child: Container(
                    width: v(38),
                    height: v(38),
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.cream, width: 3),
                    ),
                    child: Icon(
                      Icons.photo_camera_rounded,
                      color: AppColors.lime,
                      size: v(18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Take a photo, choose one, or remove the current one.
Future<void> showProfilePhotoOptions(
  BuildContext context, {
  required bool hasPhoto,
}) {
  final bloc = context.read<ProfileIdentityBloc>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.cream,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppResponsive.value(context, 28)),
      ),
    ),
    builder: (sheetContext) {
      double v(double base) => AppResponsive.value(sheetContext, base);
      Widget option(
        IconData icon,
        String label,
        VoidCallback onTap, {
        bool destructive = false,
      }) {
        final color = destructive ? AppColors.errorRed : AppColors.darkGreen;
        return ListTile(
          minTileHeight: v(52),
          leading: Icon(icon, color: color),
          title: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: AppResponsive.font(sheetContext, 15),
              fontWeight: FontWeight.w700,
            ),
          ),
          onTap: () {
            Navigator.of(sheetContext).pop();
            onTap();
          },
        );
      }

      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(v(8), v(12), v(8), v(12)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: v(40),
                height: v(4),
                decoration: BoxDecoration(
                  color: AppColors.mutedGreen.withValues(alpha: .4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              SizedBox(height: v(12)),
              option(
                Icons.photo_camera_outlined,
                'Take a photo',
                () => bloc.add(
                  const ProfilePhotoChosen(ProfilePhotoSource.camera),
                ),
              ),
              option(
                Icons.photo_library_outlined,
                'Choose from photos',
                () => bloc.add(
                  const ProfilePhotoChosen(ProfilePhotoSource.gallery),
                ),
              ),
              if (hasPhoto)
                option(
                  Icons.delete_outline_rounded,
                  'Remove photo',
                  () => bloc.add(const ProfilePhotoRemoved()),
                  destructive: true,
                ),
            ],
          ),
        ),
      );
    },
  );
}
