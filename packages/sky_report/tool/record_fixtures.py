import json, subprocess, os, time

UA = "sky_report-dev/1.0 (you@example.com)"
BASE = "https://api.weather.gov"
OUT = "/Users/advaitmahashabde/git/sky_report/test/fixtures"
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

print(f"\nTotal fixture bytes: {total//1024} KB")
