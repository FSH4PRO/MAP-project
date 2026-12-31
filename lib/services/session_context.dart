import '../config/permissions.dart';
import '../errors/app_exception.dart';
import '../models/enums.dart';
import '../models/user.dart';

/// Holds the logged-in user. Plain Dart (no Flutter) so services can use it.
class SessionContext {
  User? _user;
  int? _instructorId;

  User? get user => _user;
  int? get instructorId => _instructorId;
  bool get isLoggedIn => _user != null;
  UserRole? get role => _user?.role;

  void start(User user, {int? instructorId}) {
    _user = user;
    _instructorId = instructorId;
  }

  void updateUser(User user) => _user = user;

  void clear() {
    _user = null;
    _instructorId = null;
  }

  bool can(Permission permission) {
    final r = role;
    return r != null && RolePermissions.has(r, permission);
  }

  /// Call at the top of every service write/read that is restricted.
  void require(Permission permission) {
    if (!isLoggedIn) {
      throw const PermissionException('يجب تسجيل الدخول أولاً');
    }
    if (!can(permission)) {
      throw const PermissionException('ليست لديك صلاحية لتنفيذ هذا الإجراء');
    }
  }

  /// Who may manage the lectures of a section: admin and registrar for any
  /// section, an instructor only for his own.
  void requireLectureScope(int sectionInstructorId) {
    require(Permission.manageLectures);
    if (role == UserRole.instructor && _instructorId != sectionInstructorId) {
      throw const PermissionException('هذه الشعبة ليست من شعبك');
    }
  }

  /// Attendance scope. Admin always passes; an instructor only for his own
  /// section.
  /// [sectionInstructorId] is sections.instructor_id of the target section.
  void requireOwnSection(int sectionInstructorId) {
    if (!isLoggedIn) {
      throw const PermissionException('يجب تسجيل الدخول أولاً');
    }
    if (role == UserRole.admin) return;
    if (role == UserRole.instructor && _instructorId == sectionInstructorId) {
      return;
    }
    throw const PermissionException('هذه الشعبة ليست من شعبك');
  }
}
