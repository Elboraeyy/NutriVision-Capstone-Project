import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../../../../core/widgets/app_motion.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_primary_pill_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../auth/domain/entities/auth_limits.dart';
import '../../../auth/presentation/bloc/auth_session_bloc.dart';
import '../bloc/profile_identity_bloc.dart';
import '../widgets/edit_profile_widgets.dart';

/// Edit profile (owner request, 2026-12-04): add or change a profile photo
/// (kept on this device) and change the name.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _name = TextEditingController(
    text: context.read<AuthSessionBloc>().state.user?.name.trim() ?? '',
  );

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _saveName() {
    FocusScope.of(context).unfocus();
    context.read<ProfileIdentityBloc>().add(ProfileNameSaved(_name.text));
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final savedName =
        context.select((AuthSessionBloc b) => b.state.user?.name.trim()) ?? '';
    final identity = context.watch<ProfileIdentityBloc>().state;
    final changed = _name.text.trim() != savedName;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocListener<ProfileIdentityBloc, ProfileIdentityState>(
        listenWhen: (previous, current) =>
            current.feedbackCounter != previous.feedbackCounter &&
            current.feedback != null,
        listener: (context, state) => AppToast.show(
          context,
          message: state.feedback!.message,
          type: state.feedback!.isError
              ? AppToastType.error
              : AppToastType.success,
        ),
        child: AppOverlayScaffold(
          header: AppFlowHeader(
            title: 'Edit profile',
            subtitle: 'Your photo and name',
            onBack: () => Navigator.maybePop(context),
          ),
          body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              v(20),
              AppOverlayScaffold.contentTop(context, AppFlowHeader.height) +
                  v(24),
              v(20),
              MediaQuery.paddingOf(context).bottom + v(32),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: AppEntrance.list([
                Center(
                  child: EditableProfileAvatar(
                    photo: identity.photo,
                    busy: identity.photoBusy,
                    onTap: () => showProfilePhotoOptions(
                      context,
                      hasPhoto: identity.photo != null,
                    ),
                  ),
                ),
                SizedBox(height: v(10)),
                Text(
                  'Your photo stays on this device.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 12),
                  ),
                ),
                SizedBox(height: v(28)),
                AppTextField(
                  label: 'Name',
                  hintText: 'Your name',
                  controller: _name,
                  keyboardType: TextInputType.name,
                  maxLength: AuthLimits.maxNameLength,
                  maxLengthMessage:
                      'Use at most ${AuthLimits.maxNameLength} characters.',
                ),
                SizedBox(height: v(24)),
                AppPrimaryPillButton(
                  label: identity.nameBusy ? 'Saving…' : 'Save name',
                  icon: Icons.check_rounded,
                  onPressed: identity.nameBusy || !changed ? null : _saveName,
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
