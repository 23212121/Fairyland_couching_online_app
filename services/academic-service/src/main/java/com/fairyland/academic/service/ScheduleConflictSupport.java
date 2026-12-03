package com.fairyland.academic.service;

import com.fairyland.academic.domain.ClassPeriod;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.Arrays;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

public final class ScheduleConflictSupport {
  private ScheduleConflictSupport() {}

  public static final DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("HH:mm");
  public static final String DEFAULT_DAYS = "MON,TUE,WED,THU,FRI,SAT";
  public static final List<String> WEEK = List.of("MON", "TUE", "WED", "THU", "FRI", "SAT");

  public static String normalizeDays(String days) {
    Set<String> parsed = parseDays(days);
    if (parsed.isEmpty()) return DEFAULT_DAYS;
    return WEEK.stream().filter(parsed::contains).collect(Collectors.joining(","));
  }

  public static Set<String> parseDays(String days) {
    if (days == null || days.isBlank()) {
      return new LinkedHashSet<>(WEEK);
    }
    return Arrays.stream(days.split("[,|/]"))
        .map(part -> part.trim().toUpperCase(Locale.ROOT))
        .map(ScheduleConflictSupport::shortDay)
        .filter(WEEK::contains)
        .collect(Collectors.toCollection(LinkedHashSet::new));
  }

  private static String shortDay(String value) {
    return switch (value) {
      case "MONDAY" -> "MON";
      case "TUESDAY" -> "TUE";
      case "WEDNESDAY" -> "WED";
      case "THURSDAY" -> "THU";
      case "FRIDAY" -> "FRI";
      case "SATURDAY" -> "SAT";
      case "SUNDAY" -> "SUN";
      default -> value.length() >= 3 ? value.substring(0, 3) : value;
    };
  }

  public static boolean daysOverlap(String left, String right) {
    Set<String> a = parseDays(left);
    Set<String> b = parseDays(right);
    for (String day : a) {
      if (b.contains(day)) return true;
    }
    return false;
  }

  public static boolean timeOverlap(String startA, String endA, String startB, String endB) {
    try {
      LocalTime s1 = parseClock(startA);
      LocalTime e1 = parseClock(endA);
      LocalTime s2 = parseClock(startB);
      LocalTime e2 = parseClock(endB);
      return s1.isBefore(e2) && s2.isBefore(e1);
    } catch (RuntimeException ex) {
      return false;
    }
  }

  public static String clock(String value) {
    return parseClock(value).format(CLOCK);
  }

  public static LocalTime parseClock(String value) {
    if (value == null || value.isBlank()) {
      throw new IllegalArgumentException("Time is required");
    }
    String text = value.trim().toUpperCase(Locale.ROOT).replace('.', ':');
    boolean pm = text.contains("PM");
    boolean am = text.contains("AM");
    text = text.replace("AM", "").replace("PM", "").trim();
    String[] parts = text.split(":");
    try {
      int hour = Integer.parseInt(parts[0].trim());
      int minute = parts.length > 1 ? Integer.parseInt(parts[1].trim().substring(0, Math.min(2, parts[1].trim().length()))) : 0;
      if (pm && hour < 12) {
        hour += 12;
      }
      if (am && hour == 12) {
        hour = 0;
      }
      return LocalTime.of(hour, minute);
    } catch (RuntimeException ex) {
      throw new IllegalArgumentException("Use a time like 08:00");
    }
  }

  public static int durationMinutes(String start, String end) {
    try {
      return (int) java.time.Duration.between(parseClock(start), parseClock(end)).toMinutes();
    } catch (RuntimeException ex) {
      return 0;
    }
  }

  public static Optional<ClassPeriod> overlapping(
      List<ClassPeriod> teacherPeriods, String start, String end, String days, UUID excludeId) {
    for (ClassPeriod row : teacherPeriods) {
      if (excludeId != null && excludeId.equals(row.getId())) continue;
      if (!daysOverlap(days, row.getDays())) continue;
      if (timeOverlap(start, end, row.getStartTime(), row.getEndTime())) {
        return Optional.of(row);
      }
    }
    return Optional.empty();
  }

  public static boolean hasInternalConflicts(List<ClassPeriod> teacherPeriods) {
    for (int i = 0; i < teacherPeriods.size(); i++) {
      ClassPeriod a = teacherPeriods.get(i);
      for (int j = i + 1; j < teacherPeriods.size(); j++) {
        ClassPeriod b = teacherPeriods.get(j);
        if (daysOverlap(a.getDays(), b.getDays())
            && timeOverlap(a.getStartTime(), a.getEndTime(), b.getStartTime(), b.getEndTime())) {
          return true;
        }
      }
    }
    return false;
  }
}
