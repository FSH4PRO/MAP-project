import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../config/permissions.dart';
import '../../models/dashboard.dart';
import '../../models/lecture.dart';
import '../../providers/dashboard_provider.dart';
import '../../services/session_context.dart';
import '../../utils/app_strings.dart';
import '../../utils/date_helpers.dart';
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/responsive_content.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DashboardProvider>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();
    final session = context.read<SessionContext>();
    final snapshot = provider.snapshot;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.dashboard),
        actions: [
          ...AppBarActions.of(context),
          IconButton(
            tooltip: AppStrings.refreshDashboard,
            onPressed: provider.loading ? null : provider.refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: provider.loading && snapshot == null
          ? const Center(child: CircularProgressIndicator())
          : provider.error != null && snapshot == null
          ? _DashboardError(message: provider.error!, onRetry: provider.refresh)
          : ResponsiveContent(
              child: RefreshIndicator(
                onRefresh: provider.refresh,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    if (provider.loading) const LinearProgressIndicator(),
                    if (provider.error != null)
                      Card(
                        color: scheme.errorContainer,
                        child: ListTile(
                          leading: Icon(
                            Icons.error_outline,
                            color: scheme.error,
                          ),
                          title: Text(provider.error!),
                          trailing: IconButton(
                            tooltip: AppStrings.retry,
                            onPressed: provider.refresh,
                            icon: const Icon(Icons.refresh),
                          ),
                        ),
                      ),
                    _WelcomeCard(
                      name: session.user?.fullName ?? '',
                      role: session.user?.role.arabicLabel ?? '',
                    ),
                    const SizedBox(height: 16),
                    _SectionHeading(
                      title: AppStrings.institutionOverview,
                      subtitle: AppStrings.currentDatabaseTotals,
                    ),
                    const SizedBox(height: 8),
                    _StatisticsGrid(snapshot: snapshot),
                    if (snapshot?.attendance != null) ...[
                      const SizedBox(height: 18),
                      _AttendanceSummaryCard(summary: snapshot!.attendance!),
                    ],
                    if (session.can(Permission.viewAttendance)) ...[
                      const SizedBox(height: 18),
                      _SectionHeading(
                        title: AppStrings.attendanceTrend,
                        subtitle: AppStrings.monthlyAttendanceTrend,
                      ),
                      const SizedBox(height: 8),
                      _TrendCard(points: snapshot?.trends ?? const []),
                      const SizedBox(height: 18),
                      _SectionHeading(
                        title: AppStrings.recentAttendanceActivity,
                      ),
                      const SizedBox(height: 8),
                      _RecentAttendanceCard(
                        items: snapshot?.recentAttendance ?? const [],
                      ),
                    ],
                    if (session.can(Permission.viewLectures)) ...[
                      const SizedBox(height: 18),
                      _SectionHeading(title: AppStrings.recentLectures),
                      const SizedBox(height: 8),
                      _RecentLecturesCard(
                        items: snapshot?.recentLectures ?? const [],
                      ),
                    ],
                    const SizedBox(height: 18),
                    _SectionHeading(title: AppStrings.quickNavigation),
                    const SizedBox(height: 8),
                    _QuickNavigation(session: session),
                  ],
                ),
              ),
            ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.name, required this.role});
  final String name;
  final String role;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              child: const Icon(Icons.waving_hand_outlined),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${AppStrings.welcome}، $name',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(role, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatisticsGrid extends StatelessWidget {
  const _StatisticsGrid({required this.snapshot});
  final DashboardSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final items = <({String label, int? value, IconData icon})>[
      (
        label: AppStrings.totalStudents,
        value: snapshot?.totalStudents,
        icon: Icons.groups,
      ),
      (
        label: AppStrings.totalInstructors,
        value: snapshot?.totalInstructors,
        icon: Icons.badge,
      ),
      (
        label: AppStrings.totalSubjects,
        value: snapshot?.totalSubjects,
        icon: Icons.menu_book,
      ),
      (
        label: AppStrings.totalSections,
        value: snapshot?.totalSections,
        icon: Icons.view_list,
      ),
      (
        label: AppStrings.totalLectures,
        value: snapshot?.totalLectures,
        icon: Icons.event,
      ),
      (
        label: AppStrings.totalEnrollments,
        value: snapshot?.totalEnrollments,
        icon: Icons.how_to_reg,
      ),
      (
        label: AppStrings.attendanceRecords,
        value: snapshot?.attendance?.totalRecords,
        icon: Icons.fact_check,
      ),
    ].where((item) => item.value != null).toList();
    if (items.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(AppStrings.noStatisticsAvailable),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 900
            ? (constraints.maxWidth - 36) / 4
            : constraints.maxWidth >= 560
            ? (constraints.maxWidth - 24) / 3
            : (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: _MetricCard(
                  label: item.label,
                  value: formatArabicNumber(item.value!),
                  icon: item.icon,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(child: Icon(icon)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: Theme.of(context).textTheme.headlineSmall),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _AttendanceSummaryCard extends StatelessWidget {
  const _AttendanceSummaryCard({required this.summary});
  final AttendanceSummary summary;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.attendanceSummary,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                '${summary.attendancePercentage.toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.displaySmall,
              ),
              Text(
                '${formatArabicNumber(summary.expectedSessions)} ${AppStrings.expectedSessions}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (summary.attendancePercentage / 100).clamp(0, 1),
            minHeight: 8,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              Text(
                '${AppStrings.present} ${formatArabicNumber(summary.present)}',
              ),
              Text(
                '${AppStrings.absent} ${formatArabicNumber(summary.absent)}',
              ),
              Text('${AppStrings.late} ${formatArabicNumber(summary.late)}'),
              Text(
                '${AppStrings.excused} ${formatArabicNumber(summary.excused)}',
              ),
              Text(
                '${AppStrings.recorded} ${formatArabicNumber(summary.totalRecords)}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.attendanceSummaryDenominator,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.points});
  final List<AttendanceTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const _EmptyCard(message: AppStrings.noEligibleSessions);
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final point in points)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 420;
                    final month = Text(formatArabicMonth(point.month));
                    final progress = LinearProgressIndicator(
                      value: (point.percentage / 100).clamp(0, 1),
                      minHeight: 10,
                    );
                    final percent = SizedBox(
                      width: compact ? null : 52,
                      child: Text(
                        formatArabicPercent(
                          point.percentage,
                          fractionDigits: 0,
                        ),
                        textAlign: TextAlign.end,
                      ),
                    );
                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(child: month),
                              percent,
                            ],
                          ),
                          const SizedBox(height: 6),
                          progress,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        SizedBox(width: 110, child: month),
                        Expanded(child: progress),
                        const SizedBox(width: 10),
                        percent,
                      ],
                    );
                  },
                ),
              ),
            const SizedBox(height: 6),
            Text(
              AppStrings.trendDenominator,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentLecturesCard extends StatelessWidget {
  const _RecentLecturesCard({required this.items});
  final List<Lecture> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _EmptyCard(message: AppStrings.noScheduledLectures);
    }
    return Card(
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            ListTile(
              leading: Icon(
                items[index].isCancelled
                    ? Icons.event_busy
                    : Icons.event_available,
              ),
              title: Text(
                '${items[index].subjectName ?? AppStrings.subject} · ${AppStrings.section} ${items[index].sectionNumber ?? ''}',
              ),
              subtitle: Text(
                '${formatArabicDate(items[index].lectureDate)} · ${items[index].startTime}–${items[index].endTime}',
              ),
              trailing: Text(_lectureStatus(items[index].status)),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentAttendanceCard extends StatelessWidget {
  const _RecentAttendanceCard({required this.items});
  final List<RecentAttendanceActivity> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _EmptyCard(message: AppStrings.noAttendanceActivity);
    }
    return Card(
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(items[index].studentName),
              subtitle: Text(
                '${items[index].studentNumber} · ${items[index].subjectName} · ${formatArabicDate(items[index].lectureDate)} · ${_status(items[index].status)}',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _status(String status) => switch (status) {
  'present' => AppStrings.present,
  'absent' => AppStrings.absent,
  'late' => AppStrings.late,
  'excused' => AppStrings.excused,
  _ => status,
};

String _lectureStatus(String status) => switch (status) {
  'cancelled' => AppStrings.cancelled,
  'completed' => AppStrings.completed,
  'scheduled' => AppStrings.scheduled,
  _ => status,
};

class _QuickNavigation extends StatelessWidget {
  const _QuickNavigation({required this.session});
  final SessionContext session;

  @override
  Widget build(BuildContext context) {
    final links =
        <({String title, String route, IconData icon, Permission permission})>[
          (
            title: AppStrings.students,
            route: AppRoutes.students,
            icon: Icons.groups,
            permission: Permission.viewStudents,
          ),
          (
            title: AppStrings.instructors,
            route: AppRoutes.instructors,
            icon: Icons.badge,
            permission: Permission.viewInstructors,
          ),
          (
            title: AppStrings.subjects,
            route: AppRoutes.subjects,
            icon: Icons.menu_book,
            permission: Permission.manageSubjects,
          ),
          (
            title: AppStrings.sections,
            route: AppRoutes.sections,
            icon: Icons.view_list,
            permission: Permission.manageSections,
          ),
          (
            title: AppStrings.lectures,
            route: AppRoutes.lectures,
            icon: Icons.event,
            permission: Permission.viewLectures,
          ),
          (
            title: AppStrings.takeAttendance,
            route: AppRoutes.selectLecture,
            icon: Icons.fact_check,
            permission: Permission.recordAttendance,
          ),
          (
            title: AppStrings.attendanceHistoryQuickLink,
            route: AppRoutes.attendanceHistory,
            icon: Icons.history,
            permission: Permission.viewAttendance,
          ),
          (
            title: AppStrings.attendanceReportQuickLink,
            route: AppRoutes.attendanceReport,
            icon: Icons.bar_chart,
            permission: Permission.viewReports,
          ),
        ].where((link) => session.can(link.permission)).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final link in links)
          ActionChip(
            avatar: Icon(link.icon, size: 18),
            label: Text(link.title),
            onPressed: () => Navigator.of(context).pushNamed(link.route),
          ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      if (subtitle != null)
        Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Center(child: Text(message)),
    ),
  );
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off,
            size: 42,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text(AppStrings.retry),
          ),
        ],
      ),
    ),
  );
}
