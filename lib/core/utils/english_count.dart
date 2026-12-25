/// "1 day", "2 days".
String englishCount(int count, String unit) =>
    '$count $unit${count == 1 ? '' : 's'}';
