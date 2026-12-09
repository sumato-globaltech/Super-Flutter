import 'package:equatable/equatable.dart';

import 'access_rule.dart';
import 'user.dart';

/// Role values sent by the API. Add the roles your backend defines.
abstract final class Roles {
  static const superAdmin = 'super-admin';
  static const admin = 'admin';
  static const user = 'user';
}

/// Permissions the app checks (`<module>.<feature>`). Add one per feature
/// rule, e.g. `static const ordersView = 'orders.view';`.
abstract final class Permissions {}

/// What the signed-in user may do, as the API reported it on login or `/me`.
class AccessPolicy extends Equatable {
  const AccessPolicy({
    required this.isSignedIn,
    this.role,
    this.permissions = const {},
    this.profileActive = false,
  });

  factory AccessPolicy.fromUser(User? user) => user == null
      ? AccessPolicy.signedInWithoutDetails
      : AccessPolicy(
          isSignedIn: true,
          role: user.role?.value,
          permissions: user.permissions,
          profileActive: user.profileActive,
        );

  static const guest = AccessPolicy(isSignedIn: false);

  /// Signed in, but the user details are not known yet: only rules that need
  /// nothing more than a session pass.
  static const signedInWithoutDetails = AccessPolicy(isSignedIn: true);

  final bool isSignedIn;
  final String? role;
  final Set<String> permissions;
  final bool profileActive;

  bool allows(AccessRule rule) => rule.allows(this);

  bool can(String permission) => allows(AccessRule.permission(permission));

  @override
  List<Object?> get props => [isSignedIn, role, permissions, profileActive];
}
