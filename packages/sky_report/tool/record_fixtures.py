"""Records live api.weather.gov payloads into test/fixtures/."""
import argparse, json, subprocess, os, time

UA = "sky_report-dev/1.0 (you@example.com)"  # set a real contact before running
BASE = "https://api.weather.gov"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "test", "fixtures")
os.makedirs(OUT, exist_ok=True)

TOWNS = {
    "utqiagvik":  (71.29, -156.79),   # America/Anchorage, polar night / midnight sun
    "fairbanks":  (64.84, -147.72),   # America/Anchorage, high-lat normal
    "adak":       (51.88, -176.65),   # America/Adak, western Aleutians
    "seattle":    (47.61, -122.33),   # America/Los_Angeles
    "denver":     (39.74, -104.99),   # America/Denver
    "phoenix":    (33.45, -112.07),   # America/Phoenix  (no DST)
    "chicago":    (41.88,  -87.63),   # America/Chicago
    "newyork":    (40.71,  -74.01),   # America/New_York
    "miami":      (25.76,  -80.19),   # America/New_York, subtropical
    "honolulu":   (21.31, -157.86),   # Pacific/Honolulu (no DST)
    "sanjuan":    (18.47,  -66.11),   # America/Puerto_Rico (no DST)
    "guam":       (13.44,  144.79),   # Pacific/Guam, positive longitude
    "pagopago":   (-14.28,-170.70),   # Pacific/Pago_Pago, southern hemisphere
}

def get(url):
    r = subprocess.run(
        ["curl", "-sS", "--max-time", "25", "-H", f"User-Agent: {UA}",
         "-H", "Accept: application/geo+json", "-w", "\n%{http_code}", url],
        capture_output=True, text=True)
    body, _, code = r.stdout.rpartition("\n")
    if code.strip() != "200":
        raise RuntimeError(f"HTTP {code.strip()} for {url}")
    return json.loads(body)

def save(name, obj):
    p = os.path.join(OUT, name + ".json")
    with open(p, "w") as f:
        json.dump(obj, f, indent=1, ensure_ascii=False)
    return os.path.getsize(p)

def record_towns():
    total = 0
    for town, (lat, lon) in TOWNS.items():
        print(f"== {town:10s} {lat},{lon}")
        try:
            pts = get(f"{BASE}/points/{lat},{lon}")
            total += save(f"{town}_points", pts)
            pr = pts["properties"]
            print(f"   tz={pr.get('timeZone')} grid={pr.get('gridId')}")

            fc = get(pr["forecast"])
            fc["properties"]["periods"] = fc["properties"]["periods"][:14]
            total += save(f"{town}_forecast", fc)

            hr = get(pr["forecastHourly"])
            hr["properties"]["periods"] = hr["properties"]["periods"][:48]
            total += save(f"{town}_forecast_hourly", hr)

            st = get(pr["observationStations"])
            st["features"] = st["features"][:4]
            if "observationStations" in st:
                st["observationStations"] = st["observationStations"][:4]
            total += save(f"{town}_stations", st)

            for i, sid in enumerate([f["properties"]["stationIdentifier"] for f in st["features"]][:2]):
                try:
                    total += save(f"{town}_obs{i}_{sid}", get(f"{BASE}/stations/{sid}/observations/latest"))
                except Exception as e:
                    print(f"   obs {sid}: {e}")
                time.sleep(0.3)

            total += save(f"{town}_alerts", get(f"{BASE}/alerts/active?point={lat},{lon}"))
        except Exception as e:
            print(f"   FAILED: {e}")
        time.sleep(0.5)

    return total


def first_ring(geometry):
    """Outer ring of a Polygon, or of the first part of a MultiPolygon."""
    if not geometry:
        return None
    if geometry["type"] == "Polygon":
        return geometry["coordinates"][0]
    if geometry["type"] == "MultiPolygon":
        return geometry["coordinates"][0][0]
    return None


def record_area(area, zone_id=None):
    """Records statewide alerts, one zone they reference, and a point in it.

    Writes the live payload as-is to `<area>_area_alerts_live.json`. The
    curated `<area>_area_alerts.json` the tests use is assembled by hand
    from this and from `/alerts?area=..` history (see tool/README.md),
    because one live snapshot rarely holds every message type at once.
    """
    a = area.lower()
    total = 0
    live = get(f"{BASE}/alerts/active?area={area}")
    total += save(f"{a}_area_alerts_live", live)
    print(f"== area {area}: {len(live['features'])} active alerts")

    zone_url = f"{BASE}/zones/forecast/{zone_id}" if zone_id else next((z for f in live["features"]
                     for z in f["properties"].get("affectedZones", [])
                     if "/zones/forecast/" in z), None)
    if zone_url is None:
        # Nothing active: fall back to a fixed zone so the zone and points
        # fixtures can still be refreshed. AKZ844 is Fairbanks Metro.
        zone_url = f"{BASE}/zones/forecast/AKZ844"
    zone_id = zone_url.rstrip("/").split("/")[-1]
    zone = get(f"{BASE}/zones/forecast/{zone_id}")
    total += save(f"zone_forecast_{zone_id}", zone)

    ring = first_ring(zone.get("geometry"))
    if ring:
        # Vertex average: inside any convex zone and most real ones. The
        # recorded points response is checked against the zone below.
        lon = round(sum(p[0] for p in ring) / len(ring), 2)
        lat = round(sum(p[1] for p in ring) / len(ring), 2)
        pts = get(f"{BASE}/points/{lat},{lon}")
        total += save(f"zone_{zone_id}_points", pts)
        got = pts["properties"].get("forecastZone", "").split("/")[-1]
        print(f"   zone {zone_id}: point {lat},{lon} -> forecastZone {got}"
              + ("" if got == zone_id else "  (MISMATCH: pick another point)"))
    return total


ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument("--area-only", action="store_true",
                help="record only the statewide alert, zone and point fixtures")
ap.add_argument("--area", default="AK", help="state or marine area code")
ap.add_argument("--zone", help="forecast zone to record instead of the first "
                "one referenced; coastal zones can be megabytes, so pick a "
                "small one")
args = ap.parse_args()

total = 0
if not args.area_only:
    total += record_towns()
total += record_area(args.area, args.zone)
print(f"\nTotal fixture bytes: {total//1024} KB")
