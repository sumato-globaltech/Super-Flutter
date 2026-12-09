import 'package:flutter_test/flutter_test.dart';
import 'package:super_flutter/app/access/app_features.dart';
import 'package:super_flutter/domain/auth/entities/access_policy.dart';
import 'package:super_flutter/features/dashboard/routes/dashboard_route_names.dart';

const _user = AccessPolicy(isSignedIn: true, role: Roles.user);

List<String> tabsOf(AccessPolicy policy) =>
    appFeatures.navigationFor(policy).tabs.map((f) => f.id).toList();

void main() {
  test('a signed-in user gets the home tab', () {
    expect(tabsOf(_user), ['home']);
    expect(tabsOf(AccessPolicy.signedInWithoutDetails), ['home']);
  });

  test('a guest gets no tabs', () {
    expect(tabsOf(AccessPolicy.guest), isEmpty);
  });

  test('profile is a secondary feature listed on home', () {
    expect(appFeatures.secondary(_user).map((f) => f.id), ['profile']);
    expect(
      appFeatures
          .quickActions(_user, home: DashboardRouteNames.dashboard)
          .map((f) => f.id),
      ['profile'],
    );
  });

  test('feature ids are unique', () {
    final ids = appFeatures.features.map((f) => f.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('home and profile need a session', () {
    expect(appFeatures.canOpen('/profile', AccessPolicy.guest), isFalse);
    expect(appFeatures.canOpen('/profile', _user), isTrue);
  });
}
