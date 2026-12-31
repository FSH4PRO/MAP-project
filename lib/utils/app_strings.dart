/// Arabic UI strings shared by the shell and my screens.
/// (Screens written earlier still use inline literals; migrate when touched.)
class AppStrings {
  static const appName = 'نظام إدارة المحاضرات والحضور';

  // Common
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const retry = 'إعادة المحاولة';
  static const required = 'هذا الحقل مطلوب';
  static const active = 'فعّال';
  static const inactive = 'معطّل';
  static const noData = 'لا توجد بيانات';

  // Drawer / app bar
  static const changePassword = 'تغيير كلمة المرور';
  static const logout = 'تسجيل الخروج';

  // Menu labels
  static const dashboard = 'لوحة التحكم';
  static const users = 'المستخدمون';
  static const students = 'الطلاب';
  static const instructors = 'المدرّسون';
  static const subjects = 'المواد';
  static const sections = 'الشعب';
  static const enrollments = 'تسجيل الطلاب';
  static const lectures = 'المحاضرات';
  static const takeAttendance = 'تسجيل الحضور';
  static const attendanceHistory = 'سجل الحضور';
  static const attendanceReport = 'تقرير الحضور';
  static const studentReport = 'تقرير الطالب';

  // Attendance
  static const attendanceManagement = 'إدارة الحضور';
  static const recordAttendance = 'تسجيل الحضور';
  static const saveAttendance = 'حفظ الحضور';
  static const attendanceSaved = 'تم حفظ الحضور بنجاح';
  static const attendanceSaveFailed = 'تعذّر حفظ الحضور';
  static const editAttendance = 'تعديل سجل الحضور';
  static const deleteAttendance = 'حذف سجل الحضور';
  static const confirmDeleteAttendance = 'هل تريد حذف سجل الحضور للطالب رقم';
  static const attendanceRecorded = 'تم تسجيل الحضور بنجاح';
  static const attendanceUpdated = 'تم تعديل سجل الحضور بنجاح';
  static const attendanceDeleted = 'تم حذف سجل الحضور بنجاح';
  static const attendanceDeleteFailed = 'تعذّر حذف سجل الحضور';
  static const chooseStudentFirst = 'يرجى اختيار طالب أولاً';
  static const noStudentsAvailable = 'لا يوجد طلاب متاحون للاختيار';
  static const enterLectureOrSelectStudent =
      'أدخل رقم محاضرة أو اختر طالباً لعرض السجل';
  static const viewLectureAttendance = 'عرض سجل المحاضرة';
  static const viewStudentAttendance = 'عرض سجل الطالب';
  static const edit = 'تعديل';
  static const delete = 'حذف';
  static const saveChanges = 'حفظ التعديلات';
  static const attendanceStatus = 'حالة الحضور';
  static const attendanceNotes = 'ملاحظات';
  static const optional = 'اختياري';
  static const present = 'حاضر';
  static const absent = 'غائب';
  static const late = 'متأخر';
  static const excused = 'غياب بعذر';
  static const total = 'الإجمالي';
  static const attendanceRate = 'نسبة الحضور';
  static const lectureNumber = 'رقم المحاضرة';
  static const student = 'الطالب';
  static const searchStudentLectureNotes =
      'ابحث باسم الطالب أو المحاضرة أو الملاحظات';
  static const anyStatus = 'كل الحالات';
  static const allStatuses = 'جميع الحالات';
  static const allLectures = 'جميع المحاضرات';
  static const lecture = 'المحاضرة';
  static const section = 'الشعبة';
  static const subject = 'المادة';
  static const instructor = 'المدرّس';
  static const fromDate = 'من تاريخ';
  static const toDate = 'إلى تاريخ';
  static const clearFilters = 'مسح التصفية';
  static const applyFilters = 'تطبيق التصفية';
  static const searchStudentNameOrNumber = 'ابحث باسم الطالب أو رقمه';
  static const attendanceRecords = 'سجلات الحضور';
  static const noMatchingAttendance = 'لا توجد سجلات حضور تطابق عناصر التصفية';
  static const noActiveEnrolledStudents =
      'لا يوجد طلاب نشطون مسجلون في هذه الشعبة';
  static const refreshLectures = 'تحديث المحاضرات';
  static const refreshHistory = 'تحديث السجل';
  static const refreshReport = 'تحديث التقرير';
  static const refreshDashboard = 'تحديث لوحة التحكم';
  static const noEligibleLectures = 'لا توجد محاضرات مؤهلة';

  // Reports
  static const reportGrouping = 'تصنيف التقرير';
  static const overallAttendance = 'الحضور العام';
  static const byStudent = 'حسب الطالب';
  static const byLecture = 'حسب المحاضرة';
  static const bySection = 'حسب الشعبة';
  static const bySubject = 'حسب المادة';
  static const byInstructor = 'حسب المدرّس';
  static const filters = 'عوامل التصفية';
  static const allStudents = 'كل الطلاب';
  static const allInstructors = 'كل المدرّسين';
  static const allSubjects = 'كل المواد';
  static const allSections = 'كل الشعب';
  static const searchReportRows = 'ابحث في بنود التقرير';
  static const noReportMatches = 'لا توجد بيانات تطابق عناصر التصفية';
  static const copyCsv = 'نسخ بيانات CSV';
  static const csvCopied = 'تم نسخ بيانات CSV إلى الحافظة';
  static const expectedSessions = 'الجلسات المتوقعة';
  static const records = 'السجلات';
  static const absencePercentage = 'نسبة الغياب';
  static const attendanceRateExplanation =
      'تُحسب نسبة الحضور بقسمة عدد الحضور والتأخر على الجلسات المتوقعة. تشمل الجلسات المتوقعة الطلاب المسجلين حالياً والمحاضرات التي انتهى وقتها وغير الملغاة، سواء كانت مجدولة أو مكتملة. يبقى الغياب والغياب بعذر والجلسات التي لم يُسجّل حضورها في المقام، ولا تدخل في البسط. تُستبعد المحاضرات الملغاة والقادمة. تصفية حالة الحضور لا تغيّر النسبة.';

  // Dashboard
  static const institutionOverview = 'نظرة عامة على المؤسسة';
  static const currentDatabaseTotals = 'الإجماليات الحالية من قاعدة البيانات';
  static const totalStudents = 'إجمالي الطلاب';
  static const totalInstructors = 'إجمالي المدرّسين';
  static const totalSubjects = 'إجمالي المواد';
  static const totalSections = 'إجمالي الشعب';
  static const totalLectures = 'إجمالي المحاضرات';
  static const totalEnrollments = 'إجمالي التسجيلات';
  static const attendanceTrend = 'اتجاهات الحضور';
  static const monthlyAttendanceTrend =
      'الجلسات الحاضرة شهرياً مقارنة بالجلسات المتوقعة';
  static const recentAttendanceActivity = 'أحدث حركة للحضور';
  static const recentLectures = 'أحدث المحاضرات';
  static const quickNavigation = 'التنقل السريع';
  static const noStatisticsAvailable = 'لا تتوفر إحصائيات لهذا الحساب';
  static const attendanceSummary = 'ملخص الحضور';
  static const welcome = 'مرحباً';
  static const recorded = 'المسجل';
  static const noLectures = 'لا توجد محاضرات';
  static const cancelled = 'ملغاة';
  static const completed = 'مكتملة';
  static const scheduled = 'مجدولة';
  static const attendanceSummaryDenominator =
      'النسبة = الحضور والتأخر مقسوماً على الجلسات المتوقعة. الغياب بعذر ضمن المقام، والجلسات غير المسجلة لا تُعد غياباً.';
  static const trendDenominator =
      'لكل شهر: الحضور والتأخر مقسومان على جلسات التسجيل النشط في المحاضرات غير الملغاة.';
  static const lecturesInSelectedScope = 'المحاضرات ضمن النطاق المحدد';
  static const lectureStatus = 'حالة المحاضرة';
  static const attendanceReportQuickLink = 'تقارير الحضور';
  static const attendanceHistoryQuickLink = 'سجل الحضور';
  static const noEligibleSessions = 'لا توجد جلسات مؤهلة حتى الآن';
  static const noScheduledLectures = 'لا توجد محاضرات مجدولة';
  static const noAttendanceActivity = 'لم يتم تسجيل أي نشاط للحضور';
  static const searchSubjectSectionDateTopic =
      'ابحث بالمادة أو الشعبة أو التاريخ أو الموضوع';
  static const highestAbsence = 'الأعلى غياباً';

  // Users
  static const addUser = 'إضافة مستخدم';
  static const fullName = 'الاسم الكامل';
  static const username = 'اسم المستخدم';
  static const email = 'البريد الإلكتروني (اختياري)';
  static const password = 'كلمة المرور';
  static const confirmPassword = 'تأكيد كلمة المرور';
  static const role = 'الدور';
  static const accountActive = 'الحساب فعّال';
  static const userCreated = 'تمت إضافة المستخدم';
  static const confirmDeactivate =
      'تعطيل هذا الحساب؟ لن يتمكن من تسجيل الدخول.';
  static const confirmActivate = 'تفعيل هذا الحساب؟';
  static const editUser = 'تعديل بيانات المستخدم';
  static const userSaved = 'تم حفظ بيانات المستخدم';
  static const userDetails = 'بيانات المستخدم';
  static const emailLabel = 'البريد الإلكتروني';
  static const status = 'حالة الحساب';
  static const createdAt = 'تاريخ الإنشاء';

  // Instructors
  static const addInstructor = 'إضافة مدرّس';
  static const editInstructor = 'تعديل بيانات المدرّس';
  static const employeeNumber = 'رقم الموظف (اختياري)';
  static const specialization = 'التخصص (اختياري)';
  static const instructorSaved = 'تم حفظ بيانات المدرّس';

  // Errors / guard
  static const notFoundPage = 'الصفحة غير موجودة';
  static const underConstruction = 'قيد الإنشاء';
}
