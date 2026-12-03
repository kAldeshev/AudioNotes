/// Removes parts other calendars do not understand or would misread.
String stripLocalRRuleParts(String rrule) => rrule
    .split(';')
    .where((p) =>
        !p.startsWith('X-START=') &&
        !p.startsWith('BYHOUR=') &&
        !p.startsWith('BYMINUTE='))
    .join(';');
