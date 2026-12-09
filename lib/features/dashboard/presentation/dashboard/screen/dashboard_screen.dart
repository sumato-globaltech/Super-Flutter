import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:super_flutter/app/access/app_features.dart';
import 'package:super_flutter/app/config/app_config.dart';
import 'package:super_flutter/core/constants/constants.dart';
import 'package:super_flutter/core/di/injection.dart';
import 'package:super_flutter/core/localization/app_localizations.dart';
import 'package:super_flutter/core/ui/theme/app_spacing.dart';
import 'package:super_flutter/core/ui/widgets/app_empty_view.dart';
import 'package:super_flutter/core/ui/widgets/confirm_sheet.dart';
import 'package:super_flutter/features/auth/session/bloc/auth_cubit.dart';
import 'package:super_flutter/features/dashboard/routes/dashboard_route_names.dart';
import 'package:super_flutter/features/ui_gallery/routes/ui_gallery_route_names.dart';

import '../bloc/dashboard_bloc.dart';
import '../bloc/dashboard_event.dart';
import '../bloc/dashboard_state.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<DashboardBloc>(),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = context.select((AuthCubit cubit) => cubit.state.user);
    final access = context.select((AuthCubit cubit) => cubit.state.access);
    final actions = appFeatures.quickActions(
      access,
      home: DashboardRouteNames.dashboard,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(Constants.appName),
        actions: [
          if (!getIt<AppConfig>().isProduction)
            IconButton(
              tooltip: l10n.uiGallery,
              icon: const Icon(PhosphorIconsRegular.squaresFour),
              onPressed: () => context.push(UiGalleryRouteNames.root),
            ),
          const _SignOutButton(),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: AppSpacing.pagePadding,
          children: [
            AppEmptyView(
              icon: PhosphorIconsRegular.house,
              title: l10n.home,
              message: user?.name,
            ),
            for (final feature in actions)
              ListTile(
                leading: Icon(feature.icon),
                title: Text(feature.title(l10n)),
                trailing: const Icon(PhosphorIconsRegular.caretRight),
                onTap: () => context.push(feature.path),
              ),
          ],
        ),
      ),
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<DashboardBloc, DashboardState>(
      builder: (context, state) {
        if (state.isSubmitting) {
          return const Padding(
            padding: EdgeInsets.all(14),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        // The value says whether every device is signed out.
        return PopupMenuButton<bool>(
          tooltip: l10n.signOut,
          icon: const Icon(Icons.logout_outlined),
          itemBuilder: (_) => [
            PopupMenuItem(value: false, child: Text(l10n.signOut)),
            PopupMenuItem(value: true, child: Text(l10n.signOutAllDevices)),
          ],
          onSelected: (allDevices) async {
            final bloc = context.read<DashboardBloc>();
            final confirmed = await ConfirmSheet.confirm(
              context,
              title: allDevices
                  ? l10n.signOutAllConfirmTitle
                  : l10n.signOutConfirmTitle,
              description: allDevices
                  ? l10n.signOutAllConfirmMessage
                  : l10n.signOutConfirmMessage,
              confirmText: allDevices ? l10n.signOutAllDevices : l10n.signOut,
              icon: const Icon(Icons.logout_outlined),
            );
            if (confirmed) {
              bloc.add(DashboardSignOutRequested(allDevices: allDevices));
            }
          },
        );
      },
    );
  }
}
