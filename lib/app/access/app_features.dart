import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:super_flutter/core/localization/app_localizations.dart';
import 'package:super_flutter/domain/auth/entities/access_rule.dart';
import 'package:super_flutter/features/dashboard/routes/dashboard_route_names.dart';

import 'feature_registry.dart';

/// Every feature of the app, with the rule that decides who may open it.
/// Tabs are built from the allowed features that declare an [AppTab];
/// a feature without routes of its own shows a placeholder screen.
final appFeatures = FeatureRegistry([
  const AppFeature(
    id: 'home',
    path: DashboardRouteNames.dashboard,
    rule: AccessRule.signedIn(),
    title: _home,
    icon: PhosphorIconsRegular.house,
    tab: AppTab(
      icon: PhosphorIconsRegular.house,
      activeIcon: PhosphorIconsFill.house,
      priority: 0,
    ),
  ),
  const AppFeature(
    id: 'profile',
    path: '/profile',
    rule: AccessRule.signedIn(),
    title: _profile,
    icon: PhosphorIconsRegular.user,
  ),
]);

String _home(AppLocalizations l10n) => l10n.home;
String _profile(AppLocalizations l10n) => l10n.profile;
