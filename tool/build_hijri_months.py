"""Writes lib/features/hijri_calendar/domain/entities/official_hijri_months.dart.

    pip install astronomy-engine==2.1.19
    python3 tool/build_hijri_months.py

The religious ministers of Brunei, Indonesia, Malaysia and Singapore (MABIMS)
begin a Hijri month on the day after the first sunset at which the moon is at
least 3 degrees high and 6.4 degrees away from the sun. The countries read the
second number differently:

- Indonesia measures it from the centre of the earth, and it is enough that
  both hold somewhere in the country.
- Malaysia measures it as seen from the ground. Its national reference place
  is Teluk Kemang. Singapore publishes the same calendar.

A published calendar goes before the calculation: see PUBLISHED. When a new
one appears, add its month starts to test/official_hijri_months_test.dart, and
where it differs from the table also here.
"""

import datetime as dt
import pathlib

import astronomy as sky

OUT = "lib/features/hijri_calendar/domain/entities/official_hijri_months.dart"

# The tables begin with a month that begins on the same day in all calendars,
# so that no date is missing or double where Umm al-Qura takes over.
FIRST = (1443, 8)
FIRST_DAY = dt.date(2022, 3, 4)
LAST_YEAR = 1500

HEIGHT = 3.0
DISTANCE = 6.4

INDONESIA = [
    # latitude, longitude, hours from UTC
    (5.89, 95.32, 7),  # Sabang
    (-2.03, 99.59, 7),  # Mentawai
    (-3.80, 102.25, 7),  # Bengkulu
    (-7.03, 106.55, 7),  # Pelabuhan Ratu
    (-10.90, 122.85, 8),  # Rote
    (-8.50, 140.40, 9),  # Merauke
]
MALAYSIA = [(2.45, 101.85, 8)]  # Teluk Kemang

# First days that the government published and the calculation misses.
PUBLISHED = {
    "malaysia": {
        # The moon was seen on the evening before, 0.3 degrees too close to
        # the sun.
        (1443, 10): dt.date(2022, 5, 2),
        # In the calendar of 2027, 0.06 degrees too close to the sun.
        (1449, 8): dt.date(2027, 12, 29),
    },
}


def moon_at_sunset(latitude, longitude, zone, day):
    """Height and distance from the sun, from the ground and from the centre."""
    place = sky.Observer(latitude, longitude, 0)
    noon = sky.Time.Make(day.year, day.month, day.day, 12 - zone, 0, 0)
    sunset = sky.SearchRiseSet(sky.Body.Sun, place, sky.Direction.Set, noon, 1)
    moon = sky.Equator(sky.Body.Moon, sunset, place, True, True)
    sun = sky.Equator(sky.Body.Sun, sunset, place, True, True)
    height = sky.Horizon(
        sunset, place, moon.ra, moon.dec, sky.Refraction.Normal
    ).altitude
    ground = sky.AngleBetween(moon.vec, sun.vec)
    centre = sky.AngleBetween(
        sky.GeoVector(sky.Body.Moon, sunset, True),
        sky.GeoVector(sky.Body.Sun, sunset, True),
    )
    return sunset, height, ground, centre


def is_new_moon(day, conjunction, places, from_centre):
    for latitude, longitude, zone in places:
        sunset, height, ground, centre = moon_at_sunset(
            latitude, longitude, zone, day
        )
        distance = centre if from_centre else ground
        if (
            sunset.ut > conjunction.ut
            and height >= HEIGHT
            and distance >= DISTANCE
        ):
            return True
    return False


def month_starts(places, from_centre, published):
    """The first day of every month from FIRST to the one after LAST_YEAR."""
    year, month = FIRST
    starts = []
    conjunction = sky.SearchMoonPhase(
        0, sky.Time.Make(2022, 2, 25, 0, 0, 0), 40
    )
    while year <= LAST_YEAR or month == 1:
        evening = conjunction.Utc().date()
        while not is_new_moon(evening, conjunction, places, from_centre):
            evening += dt.timedelta(days=1)
        first = evening + dt.timedelta(days=1)
        starts.append(published.get((year, month), first))
        if year > LAST_YEAR:
            break
        month += 1
        if month > 12:
            year, month = year + 1, 1
        conjunction = sky.SearchMoonPhase(0, conjunction.AddDays(20), 40)
    return starts


def table(name, comment, starts):
    lengths = [(b - a).days for a, b in zip(starts, starts[1:])]
    assert starts[0] == FIRST_DAY, starts[0]
    assert set(lengths) == {29, 30}, set(lengths)
    digits = "".join("0" if length == 30 else "9" for length in lengths)
    # The first year has no months before FIRST.
    digits = " " * (FIRST[1] - 1) + digits
    years = [digits[i : i + 12].strip() for i in range(0, len(digits), 12)]
    assert len(years) == LAST_YEAR - FIRST[0] + 1
    lines = [f"/// {line}".rstrip() for line in comment]
    lines.append(f"const List<String> {name} = [")
    for i, months in enumerate(years):
        lines.append(f"  '{months}', // {FIRST[0] + i}")
    lines.append("];")
    return "\n".join(lines)


def main():
    parts = [
        "// Written by tool/build_hijri_months.py. Do not edit by hand.",
        "\n".join(
            [
                "/// The first month in the tables below and the day it begins, "
                "in both the same",
                "/// as on the Umm al-Qura calendar.",
                f"const int officialHijriFirstYear = {FIRST[0]};",
                f"const int officialHijriFirstMonth = {FIRST[1]};",
                "final DateTime officialHijriFirstDay = "
                f"DateTime.utc({FIRST_DAY.year}, {FIRST_DAY.month}, "
                f"{FIRST_DAY.day});",
            ]
        ),
        table(
            "indonesianHijriMonths",
            [
                "The months of Indonesia's government, a line for each year "
                "and a digit for each",
                "month: 9 for 29 days, 0 for 30 days.",
            ],
            month_starts(INDONESIA, True, PUBLISHED.get("indonesia", {})),
        ),
        table(
            "malaysianHijriMonths",
            [
                "The months of the governments of Malaysia and Singapore, "
                "written the same way.",
            ],
            month_starts(MALAYSIA, False, PUBLISHED.get("malaysia", {})),
        ),
    ]
    root = pathlib.Path(__file__).resolve().parent.parent
    (root / OUT).write_text("\n\n".join(parts) + "\n")


if __name__ == "__main__":
    main()
