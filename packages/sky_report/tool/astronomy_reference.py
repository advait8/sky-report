"""Writes test/fixtures/astronomy_reference.json from Swiss Ephemeris.

    pip install pyswisseph==2.10.3.2
    python3 tool/astronomy_reference.py

Runs offline: pyswisseph's built-in Moshier ephemeris is good to a few
arcseconds for the moon. Rise and set use the almanac convention of the US
Naval Observatory: upper limb, sea level, 34 arcminutes of refraction.

Rises and sets are Unix seconds, positive for a rise and negative for a set,
to keep a year of every event in five places reviewably small.
"""

import datetime as dt
import json
import pathlib

import swisseph as swe

EPHEMERIS = swe.FLG_MOSEPH
UNIX_EPOCH = 2440587.5
PLACES = {
    "anchorage": (61.22, -149.90),
    "utqiagvik": (71.29, -156.79),
    "juneau": (58.30, -134.42),
    "kodiak": (57.79, -152.41),
    "guam": (13.44, 144.79),
}
UTC = dt.timezone.utc
# Two days either side, so every local day of 2026 is complete everywhere.
FIRST = dt.datetime(2025, 12, 30, tzinfo=UTC)
LAST = dt.datetime(2027, 1, 3, tzinfo=UTC)


def julian(when):
    return when.timestamp() / 86400 + UNIX_EPOCH


def iso(jd):
    seconds = round((jd - UNIX_EPOCH) * 86400)
    return dt.datetime.fromtimestamp(seconds, UTC).strftime(
        "%Y-%m-%dT%H:%M:%SZ")


def events(body, lat, lon):
    """Every rise (positive) and set (negative) between FIRST and LAST."""
    found = set()
    for sign, flag in ((1, swe.CALC_RISE), (-1, swe.CALC_SET)):
        t = julian(FIRST)
        while t < julian(LAST):
            status, times = swe.rise_trans_true_hor(
                t, body, flag | swe.BIT_NO_REFRACTION, (lon, lat, 0),
                0, 0, -34 / 60, EPHEMERIS)
            if status != 0:  # circumpolar: nothing in the next day or so
                t += 0.5
                continue
            if times[0] < julian(LAST):
                found.add(sign * round((times[0] - UNIX_EPOCH) * 86400))
            t = times[0] + 0.02
    return sorted(found, key=abs)


def elongation(jd):
    moon, sun = (swe.calc_ut(jd, b, EPHEMERIS)[0][0] for b in (swe.MOON, swe.SUN))
    return (moon - sun) % 360


def phases():
    """New, quarter and full moons, by bisecting apparent elongation."""
    out = []
    jd, end = julian(FIRST), julian(LAST)
    names = ["newMoon", "firstQuarter", "fullMoon", "lastQuarter"]
    while jd < end:
        quarter = int(elongation(jd + 1) // 90)
        if int(elongation(jd) // 90) != quarter:
            low, high = jd, jd + 1
            while high - low > 1e-6:
                middle = (low + high) / 2
                if int(elongation(middle) // 90) == quarter:
                    high = middle
                else:
                    low = middle
            out.append([names[quarter], iso(high)])
        jd += 1
    return out


def horizontal(body, jd, lat, lon):
    swe.set_topo(lon, lat, 0)
    flags = EPHEMERIS | swe.FLG_EQUATORIAL | swe.FLG_TOPOCTR
    equatorial = swe.calc_ut(jd, body, flags)[0][:3]
    azimuth, altitude, _ = swe.azalt(
        jd, swe.EQU2HOR, (lon, lat, 0), 0, 0, equatorial)
    # Swiss Ephemeris counts azimuth from south.
    return [round(altitude, 4), round((azimuth + 180) % 360, 4)]


def samples():
    """Position, phase and illumination every 11 days, 5 hours and 17 minutes."""
    out = []
    when = FIRST
    while when < LAST:
        jd = julian(when)
        out.append({
            "at": iso(jd),
            "phaseFraction": round(elongation(jd) / 360, 6),
            "illuminated": round(swe.pheno_ut(jd, swe.MOON, EPHEMERIS)[1], 5),
            "places": {
                name: {
                    "moon": horizontal(swe.MOON, jd, lat, lon),
                    "sun": horizontal(swe.SUN, jd, lat, lon),
                }
                for name, (lat, lon) in PLACES.items()
            },
        })
        when += dt.timedelta(days=11, hours=5, minutes=17)
    return out


def main():
    reference = {
        "source": f"Swiss Ephemeris {swe.version} via pyswisseph, "
                  "Moshier ephemeris, tool/astronomy_reference.py",
        "phases": phases(),
        "samples": samples(),
        "places": {
            name: {
                "lat": lat,
                "lon": lon,
                "moon": events(swe.MOON, lat, lon),
                "sun": events(swe.SUN, lat, lon),
            }
            for name, (lat, lon) in PLACES.items()
        },
    }
    path = pathlib.Path(__file__).parent.parent / "test/fixtures"
    path = path / "astronomy_reference.json"
    path.write_text(json.dumps(reference, separators=(",", ":")) + "\n")
    print(path, path.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
