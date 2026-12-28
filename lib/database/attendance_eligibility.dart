/// SQL predicate shared by attendance percentages and dashboard trends.
/// Lecture dates and times are stored as local calendar/time strings.
const String eligibleLecturePredicate =
    "l.status <> 'cancelled' AND "
    "datetime(l.lecture_date || ' ' || l.end_time) "
    "<= datetime('now', 'localtime')";

/// A student can receive new attendance only while their account is active.
const String eligibleStudentPredicate = 'st.is_active = 1';
