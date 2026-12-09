import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_flutter/app/access/feature_registry.dart';
import 'package:super_flutter/app/router/app_router.dart';
import 'package:super_flutter/app/router/routes_names.dart';
import 'package:super_flutter/core/localization/app_localizations.dart';
import 'package:super_flutter/domain/auth/entities/access_policy.dart';
import 'package:super_flutter/domain/auth/entities/access_rule.dart';
import 'package:super_flutter/features/auth/routes/auth_route_names.dart';
import 'package:super_flutter/features/auth/session/bloc/auth_state.dart';
import 'package:super_flutter/features/dashboard/routes/dashboard_route_names.dart';

String _title(AppLocalizations l10n) => l10n.home;

AppFeature _feature(String path, AccessRule rule) => AppFeature(
  id: path,
  path: path,
  rule: rule,
  title: _title,
  icon: Icons.circle,
);

void main() {
  const login = AuthRouteNames.login;
  const dashboard = DashboardRouteNames.dashboard;

  String? redirect(String location, AuthStatus status, {bool update = false}) =>
      resolveRedirect(
        location: location,
        status: status,
        updateRequired: update,
      );

  group('resolveRedirect', () {
    test('a password that must change holds the user on its screen', () {
      const change = AuthRouteNames.changePassword;
      String? forced(String location) => resolveRedirect(
        location: location,
        status: AuthStatus.authenticated,
        updateRequired: false,
        passwordChangeRequired: true,
      );
      expect(forced(dashboard), change);
      expect(forced(login), change);
      expect(forced(RouteNames.splash), change);
      expect(forced(change), isNull);

      // Changed, the screen lets go; it can still be opened on purpose.
      expect(redirect(change, AuthStatus.authenticated), isNull);
      expect(redirect(login, AuthStatus.authenticated), dashboard);
      // Signed out from it, the user goes to login.
      expect(redirect(change, AuthStatus.unauthenticated), login);
    });

    test('force update wins over everything', () {
      expect(
        redirect(dashboard, AuthStatus.authenticated, update: true),
        RouteNames.forceUpdate,
      );
      expect(
        redirect(
          RouteNames.forceUpdate,
          AuthStatus.authenticated,
          update: true,
        ),
        isNull,
      );
    });

    test('app launch goes to login or home', () {
      expect(redirect(RouteNames.splash, AuthStatus.unauthenticated), login);
      expect(redirect(RouteNames.splash, AuthStatus.authenticated), dashboard);
    });

    test('unauthenticated users are kept on login', () {
      expect(redirect(dashboard, AuthStatus.unauthenticated), login);
      expect(redirect(login, AuthStatus.unauthenticated), isNull);
    });

    test('authenticated users leave login and can browse freely', () {
      expect(redirect(login, AuthStatus.authenticated), dashboard);
      expect(redirect(dashboard, AuthStatus.authenticated), isNull);
      expect(redirect('/anything', AuthStatus.authenticated), isNull);
    });

    group('access', () {
      final registry = FeatureRegistry([
        _feature('/reports', const AccessRule.permission('reports.view')),
        _feature('/admin', const AccessRule.role(Roles.admin)),
        _feature('/info', const AccessRule.public()),
      ]);
      const viewer = AccessPolicy(
        isSignedIn: true,
        role: Roles.user,
        permissions: {'reports.view'},
      );
      const admin = AccessPolicy(isSignedIn: true, role: Roles.admin);

      String? open(String location, AccessPolicy access) => resolveRedirect(
        location: location,
        status: AuthStatus.authenticated,
        updateRequired: false,
        access: access,
        registry: registry,
      );

      test('allowed routes open', () {
        expect(open('/reports', viewer), isNull);
        expect(open('/reports/01ABC', viewer), isNull);
        expect(open('/admin', admin), isNull);
        expect(open('/info', viewer), isNull);
      });

      test('a route the user may not use goes home', () {
        expect(open('/reports', admin), dashboard);
        expect(open('/admin', viewer), dashboard);
      });

      test('home never redirects, even without user details', () {
        expect(open(dashboard, AccessPolicy.signedInWithoutDetails), isNull);
        expect(open(dashboard, const AccessPolicy(isSignedIn: true)), isNull);
      });

      test('without details only public and signed-in routes open', () {
        expect(open('/info', AccessPolicy.signedInWithoutDetails), isNull);
        expect(
          open('/reports', AccessPolicy.signedInWithoutDetails),
          dashboard,
        );
      });
    });

    test('unknown status waits on splash', () {
      expect(redirect(dashboard, AuthStatus.unknown), RouteNames.splash);
      expect(redirect(RouteNames.splash, AuthStatus.unknown), isNull);
    });
  });
}
