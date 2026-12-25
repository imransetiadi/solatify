# Towns to choose from by hand

`towns.txt` is made from the data of GeoNames, <https://www.geonames.org>,
license: Creative Commons Attribution 4.0
(<https://creativecommons.org/licenses/by/4.0/>). The data comes without any
warranty.

What is in it: every town of `cities5000`, parts of towns with 100,000 people
or more, and the seats of all Indonesian provinces, kabupaten and kecamatan,
with their region, country, coordinates (rounded to 3 decimals) and time zone.

What was changed: Indonesian names of provinces, countries, regions and some
capitals, the five cities of Jakarta, how Jerusalem (Al-Quds) is shown, and the
country of seven towns in the West Bank, the Golan Heights and Azad Kashmir. All
of it is in `tool/build_towns.dart` and `tool/indonesian_regions.dart`, which
write the file. Do not edit the file by hand; change the tool and run it again.

Four lists with an empty line in between, fields separated by a tab:

1. Countries: English name, Indonesian name, other names to search by.
2. Regions: number of the country, English name, Indonesian name.
3. Time zones.
4. Towns, the largest first: name, names to search by, number of the region,
   latitude, longitude, number of the time zone, Indonesian name if different.
