String formatCalendarDay(DateTime date, {DateTime? now}) {
  final current = startOfDay(now ?? DateTime.now());
  final target = startOfDay(date);

  if (target == current) {
    return '今天';
  }
  if (target == current.subtract(const Duration(days: 1))) {
    return '昨天';
  }
  return '${target.month}月${target.day}日 ${weekdayLabel(target)}';
}

String formatDateTime(DateTime dateTime) {
  return '${dateTime.month}月${dateTime.day}日 ${formatClock(dateTime)}';
}

String formatClock(DateTime dateTime) {
  return '${_twoDigits(dateTime.hour)}:${_twoDigits(dateTime.minute)}';
}

String formatTimeRange(DateTime startAt, DateTime? endAt) {
  if (endAt == null) {
    return '${formatClock(startAt)} - 进行中';
  }
  if (isSameDay(startAt, endAt)) {
    return '${formatClock(startAt)} - ${formatClock(endAt)}';
  }
  return '${formatDateTime(startAt)} - ${formatDateTime(endAt)}';
}

String formatDuration(Duration duration) {
  final totalMinutes = duration.inMinutes;
  if (totalMinutes < 60) {
    return '$totalMinutes分钟';
  }

  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (minutes == 0) {
    return '$hours小时';
  }
  return '$hours小时$minutes分钟';
}

String formatRelativeExport(DateTime timestamp) {
  return '${timestamp.month}月${timestamp.day}日 ${formatClock(timestamp)}';
}

String formatSyncStatus(DateTime? timestamp) {
  if (timestamp == null) {
    return '还没有同步过';
  }
  return '上次同步 ${timestamp.month}月${timestamp.day}日 ${formatClock(timestamp)}';
}

String weekdayLabel(DateTime dateTime) {
  const labels = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return labels[dateTime.weekday - 1];
}

DateTime startOfDay(DateTime dateTime) {
  return DateTime(dateTime.year, dateTime.month, dateTime.day);
}

bool isSameDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
