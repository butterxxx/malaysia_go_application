class TransportGtfsAgency {
  final String agencyId;
  final String agencyName;
  final String? agencyUrl;
  final String? agencyTimezone;

  const TransportGtfsAgency({
    required this.agencyId,
    required this.agencyName,
    this.agencyUrl,
    this.agencyTimezone,
  });

  factory TransportGtfsAgency.fromMap(
      Map<String, String> map,
      ) {
    return TransportGtfsAgency(
      agencyId: map['agency_id'] ?? '',
      agencyName: map['agency_name'] ?? '',
      agencyUrl: _nullable(
        map['agency_url'],
      ),
      agencyTimezone: _nullable(
        map['agency_timezone'],
      ),
    );
  }
}

class TransportGtfsStop {
  final String stopId;
  final String? stopCode;
  final String stopName;

  final double latitude;
  final double longitude;

  final int? locationType;
  final String? parentStation;

  const TransportGtfsStop({
    required this.stopId,
    required this.stopName,
    required this.latitude,
    required this.longitude,
    this.stopCode,
    this.locationType,
    this.parentStation,
  });

  factory TransportGtfsStop.fromMap(
      Map<String, String> map,
      ) {
    return TransportGtfsStop(
      stopId: map['stop_id'] ?? '',
      stopCode: _nullable(
        map['stop_code'],
      ),
      stopName: map['stop_name'] ?? 'Bus Stop',
      latitude: double.tryParse(
        map['stop_lat'] ?? '',
      ) ??
          0,
      longitude: double.tryParse(
        map['stop_lon'] ?? '',
      ) ??
          0,
      locationType: int.tryParse(
        map['location_type'] ?? '',
      ),
      parentStation: _nullable(
        map['parent_station'],
      ),
    );
  }
}

class TransportGtfsRoute {
  final String routeId;
  final String? agencyId;

  final String routeShortName;
  final String routeLongName;

  final int routeType;

  final String? routeColor;
  final String? routeTextColor;

  const TransportGtfsRoute({
    required this.routeId,
    required this.routeShortName,
    required this.routeLongName,
    required this.routeType,
    this.agencyId,
    this.routeColor,
    this.routeTextColor,
  });

  factory TransportGtfsRoute.fromMap(
      Map<String, String> map,
      ) {
    return TransportGtfsRoute(
      routeId: map['route_id'] ?? '',
      agencyId: _nullable(
        map['agency_id'],
      ),
      routeShortName:
      map['route_short_name'] ?? '',
      routeLongName:
      map['route_long_name'] ?? '',
      routeType: int.tryParse(
        map['route_type'] ?? '',
      ) ??
          3,
      routeColor: _nullable(
        map['route_color'],
      ),
      routeTextColor: _nullable(
        map['route_text_color'],
      ),
    );
  }

  String get displayName {
    if (routeShortName.trim().isNotEmpty) {
      return routeShortName.trim();
    }

    if (routeLongName.trim().isNotEmpty) {
      return routeLongName.trim();
    }

    return routeId;
  }
}

class TransportGtfsTrip {
  final String routeId;
  final String serviceId;
  final String tripId;

  final String? tripHeadsign;
  final int? directionId;
  final String? blockId;
  final String? shapeId;

  const TransportGtfsTrip({
    required this.routeId,
    required this.serviceId,
    required this.tripId,
    this.tripHeadsign,
    this.directionId,
    this.blockId,
    this.shapeId,
  });

  factory TransportGtfsTrip.fromMap(
      Map<String, String> map,
      ) {
    return TransportGtfsTrip(
      routeId: map['route_id'] ?? '',
      serviceId: map['service_id'] ?? '',
      tripId: map['trip_id'] ?? '',
      tripHeadsign: _nullable(
        map['trip_headsign'],
      ),
      directionId: int.tryParse(
        map['direction_id'] ?? '',
      ),
      blockId: _nullable(
        map['block_id'],
      ),
      shapeId: _nullable(
        map['shape_id'],
      ),
    );
  }
}

class TransportGtfsStopTime {
  final String tripId;

  final String arrivalTime;
  final String departureTime;

  final String stopId;
  final int stopSequence;

  final int? pickupType;
  final int? dropOffType;
  final int? timepoint;

  const TransportGtfsStopTime({
    required this.tripId,
    required this.arrivalTime,
    required this.departureTime,
    required this.stopId,
    required this.stopSequence,
    this.pickupType,
    this.dropOffType,
    this.timepoint,
  });

  factory TransportGtfsStopTime.fromMap(
      Map<String, String> map,
      ) {
    return TransportGtfsStopTime(
      tripId: map['trip_id'] ?? '',
      arrivalTime: map['arrival_time'] ?? '',
      departureTime: map['departure_time'] ?? '',
      stopId: map['stop_id'] ?? '',
      stopSequence: int.tryParse(
        map['stop_sequence'] ?? '',
      ) ??
          0,
      pickupType: int.tryParse(
        map['pickup_type'] ?? '',
      ),
      dropOffType: int.tryParse(
        map['drop_off_type'] ?? '',
      ),
      timepoint: int.tryParse(
        map['timepoint'] ?? '',
      ),
    );
  }

  int? get arrivalSeconds {
    return gtfsTimeToSeconds(
      arrivalTime,
    );
  }

  int? get departureSeconds {
    return gtfsTimeToSeconds(
      departureTime,
    );
  }
}

class TransportGtfsCalendar {
  final String serviceId;

  final bool monday;
  final bool tuesday;
  final bool wednesday;
  final bool thursday;
  final bool friday;
  final bool saturday;
  final bool sunday;

  final DateTime startDate;
  final DateTime endDate;

  const TransportGtfsCalendar({
    required this.serviceId,
    required this.monday,
    required this.tuesday,
    required this.wednesday,
    required this.thursday,
    required this.friday,
    required this.saturday,
    required this.sunday,
    required this.startDate,
    required this.endDate,
  });

  factory TransportGtfsCalendar.fromMap(
      Map<String, String> map,
      ) {
    return TransportGtfsCalendar(
      serviceId: map['service_id'] ?? '',
      monday: map['monday'] == '1',
      tuesday: map['tuesday'] == '1',
      wednesday: map['wednesday'] == '1',
      thursday: map['thursday'] == '1',
      friday: map['friday'] == '1',
      saturday: map['saturday'] == '1',
      sunday: map['sunday'] == '1',
      startDate: parseGtfsDate(
        map['start_date'],
      ) ??
          DateTime(
            2000,
            1,
            1,
          ),
      endDate: parseGtfsDate(
        map['end_date'],
      ) ??
          DateTime(
            2100,
            1,
            1,
          ),
    );
  }

  bool runsOnWeekday(
      int weekday,
      ) {
    switch (weekday) {
      case DateTime.monday:
        return monday;

      case DateTime.tuesday:
        return tuesday;

      case DateTime.wednesday:
        return wednesday;

      case DateTime.thursday:
        return thursday;

      case DateTime.friday:
        return friday;

      case DateTime.saturday:
        return saturday;

      case DateTime.sunday:
        return sunday;

      default:
        return false;
    }
  }
}

class TransportGtfsCalendarDate {
  final String serviceId;
  final DateTime date;

  final int exceptionType;

  const TransportGtfsCalendarDate({
    required this.serviceId,
    required this.date,
    required this.exceptionType,
  });

  factory TransportGtfsCalendarDate.fromMap(
      Map<String, String> map,
      ) {
    return TransportGtfsCalendarDate(
      serviceId: map['service_id'] ?? '',
      date: parseGtfsDate(
        map['date'],
      ) ??
          DateTime(
            2000,
            1,
            1,
          ),
      exceptionType: int.tryParse(
        map['exception_type'] ?? '',
      ) ??
          0,
    );
  }

  bool get serviceAdded =>
      exceptionType == 1;

  bool get serviceRemoved =>
      exceptionType == 2;
}

class TransportGtfsNearbyStop {
  final TransportGtfsStop stop;
  final double distanceKm;

  const TransportGtfsNearbyStop({
    required this.stop,
    required this.distanceKm,
  });
}

DateTime? parseGtfsDate(
    String? value,
    ) {
  if (value == null) {
    return null;
  }

  final String text =
  value.trim();

  if (text.length != 8) {
    return null;
  }

  final int? year =
  int.tryParse(
    text.substring(
      0,
      4,
    ),
  );

  final int? month =
  int.tryParse(
    text.substring(
      4,
      6,
    ),
  );

  final int? day =
  int.tryParse(
    text.substring(
      6,
      8,
    ),
  );

  if (year == null ||
      month == null ||
      day == null) {
    return null;
  }

  return DateTime(
    year,
    month,
    day,
  );
}

int? gtfsTimeToSeconds(
    String? value,
    ) {
  if (value == null) {
    return null;
  }

  final List<String> parts =
  value.trim().split(
    ':',
  );

  if (parts.length < 2) {
    return null;
  }

  final int? hour =
  int.tryParse(
    parts[0],
  );

  final int? minute =
  int.tryParse(
    parts[1],
  );

  final int second =
  parts.length >= 3
      ? int.tryParse(
    parts[2],
  ) ??
      0
      : 0;

  if (hour == null ||
      minute == null) {
    return null;
  }

  return hour * 3600 +
      minute * 60 +
      second;
}

String? _nullable(
    String? value,
    ) {
  if (value == null) {
    return null;
  }

  final String text =
  value.trim();

  return text.isEmpty
      ? null
      : text;
}