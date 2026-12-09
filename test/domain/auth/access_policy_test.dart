import 'package:flutter_test/flutter_test.dart';
import 'package:super_flutter/domain/auth/entities/access_policy.dart';
import 'package:super_flutter/domain/auth/entities/access_rule.dart';
import 'package:super_flutter/domain/auth/entities/user.dart';

void main() {
  const farmer = AccessPolicy(
    isSignedIn: true,
    role: 'farmer',
    permissions: {'shipments.request'},
    profileActive: true,
  );

  group('rules', () {
    test('public allows everyone, signed in needs a session', () {
      expect(const AccessRule.public().allows(AccessPolicy.guest), isTrue);
      expect(const AccessRule.signedIn().allows(AccessPolicy.guest), isFalse);
      expect(const AccessRule.signedIn().allows(farmer), isTrue);
    });

    test('role, permission and profile check the policy', () {
      expect(const AccessRule.role('farmer').allows(farmer), isTrue);
      expect(const AccessRule.role('driver').allows(farmer), isFalse);
      expect(
        const AccessRule.permission('shipments.request')
            .allows(farmer),
        isTrue,
      );
      expect(
        const AccessRule.permission('helpdesk.manage').allows(farmer),
        isFalse,
      );
      expect(const AccessRule.profile().allows(farmer), isTrue);
    });

    test('a guest never passes role, permission or profile rules', () {
      const forged = AccessPolicy(
        isSignedIn: false,
        role: Roles.admin,
        permissions: {'helpdesk.manage'},
        profileActive: true,
      );
      expect(const AccessRule.role(Roles.admin).allows(forged), isFalse);
      expect(
        const AccessRule.permission('helpdesk.manage').allows(forged),
        isFalse,
      );
      expect(const AccessRule.profile().allows(forged), isFalse);
    });

    test('any and all combine rules', () {
      const anyProduction = AccessRule.any([
        AccessRule.permission('production.view'),
        AccessRule.permission('production.manage'),
      ]);
      const farmerWithProfile = AccessRule.all([
        AccessRule.role('farmer'),
        AccessRule.profile(),
      ]);
      const manager = AccessPolicy(
        isSignedIn: true,
        role: 'district_officer',
        permissions: {'production.manage'},
      );

      expect(anyProduction.allows(manager), isTrue);
      expect(anyProduction.allows(farmer), isFalse);
      expect(farmerWithProfile.allows(farmer), isTrue);
      expect(
        farmerWithProfile.allows(
          const AccessPolicy(isSignedIn: true, role: 'farmer'),
        ),
        isFalse,
      );
    });

    test('an empty all rule allows nothing', () {
      expect(const AccessRule.all([]).allows(farmer), isFalse);
      expect(const AccessRule.any([]).allows(farmer), isFalse);
    });

    test('rules compare by value', () {
      expect(
        const AccessRule.role('farmer'),
        const AccessRule.role('farmer'),
      );
      expect(
        const AccessRule.all([AccessRule.profile()]),
        const AccessRule.all([AccessRule.profile()]),
      );
    });
  });

  group('AccessPolicy.fromUser', () {
    test('copies role, permissions and profile', () {
      const user = User(
        id: '1',
        name: 'Farmer',
        email: 'f@example.test',
        role: UserRole(value: 'farmer', label: 'Farmer'),
        permissions: {'shipments.request'},
        profileActive: true,
      );

      expect(AccessPolicy.fromUser(user), farmer);
      expect(
        AccessPolicy.fromUser(user).can('shipments.request'),
        isTrue,
      );
    });

    test('a session without user details only counts as signed in', () {
      final policy = AccessPolicy.fromUser(null);

      expect(policy.isSignedIn, isTrue);
      expect(policy.role, isNull);
      expect(policy.permissions, isEmpty);
      expect(policy.profileActive, isFalse);
    });
  });
}
