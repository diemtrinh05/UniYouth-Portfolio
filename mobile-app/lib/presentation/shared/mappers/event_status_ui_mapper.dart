import 'package:flutter/material.dart';

import '../uniyouth_theme.dart';

import '../../../domain/entities/events/event_status.dart';

class EventStatusUiMapper {
  const EventStatusUiMapper._();

  static Color foregroundColor(int status) {
    switch (EventStatusParser.fromApiValue(status)) {
      case EventStatus.open:
      case EventStatus.ongoing:
        return UniYouthTheme.success;
      case EventStatus.closed:
      case EventStatus.cancelled:
        return UniYouthTheme.danger;
      case EventStatus.draft:
      case EventStatus.unknown:
        return const Color(0xFFE65100);
    }
  }

  static Color backgroundColor(int status, {double alpha = 0.1}) {
    return foregroundColor(status).withValues(alpha: alpha);
  }
}
