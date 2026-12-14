#!/usr/bin/env python3
"""Open-Meteo retro weather probe for Plasma2000 Weather (zero API key required)."""

from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.parse
import urllib.request
from datetime import datetime
from pathlib import Path
from typing import Any

CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "org.plasma2000.weather"
GEO_CACHE = CACHE_DIR / "geo.json"

WMO_DESC: dict[int, tuple[str, str]] = {
    0: ("Clear", "sun"),
    1: ("Mostly Clear", "sun"),
    2: ("Partly Cloudy", "partly"),
    3: ("Overcast", "cloud"),
    45: ("Fog", "fog"),
    48: ("Rime Fog", "fog"),
    51: ("Light Drizzle", "rain"),
    53: ("Drizzle", "rain"),
    55: ("Heavy Drizzle", "rain"),
    61: ("Light Rain", "rain"),
    63: ("Rain", "rain"),
    65: ("Heavy Rain", "rain"),
    66: ("Freezing Rain", "rain"),
    67: ("Freezing Rain", "rain"),
    71: ("Light Snow", "snow"),
    73: ("Snow", "snow"),
    75: ("Heavy Snow", "snow"),
    77: ("Snow Grains", "snow"),
    80: ("Showers", "rain"),
    81: ("Rain Showers", "rain"),
    82: ("Heavy Showers", "rain"),
    85: ("Snow Showers", "snow"),
    86: ("Heavy Snow", "snow"),
    95: ("Thunderstorm", "storm"),
    96: ("Hail Storm", "storm"),
    99: ("Severe Storm", "storm"),
}


def _fetch_json(url: str, timeout: float = 8.0) -> dict[str, Any]:
    req = urllib.request.Request(url, headers={"User-Agent": "Plasma2000-Weather/0.1"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _resolve_location(city: str, peek: bool = False) -> dict[str, Any]:
    city_clean = city.strip()
    cache = {}
    if not peek:
        try:
            if GEO_CACHE.exists():
                cache = json.loads(GEO_CACHE.read_text(encoding="utf-8"))
        except Exception:
            pass

    cache_key = city_clean.lower() or "__auto__"
    if not peek and cache.get("key") == cache_key and cache.get("lat") is not None:
        return cache

    loc: dict[str, Any] | None = None
    if city_clean:
        qs = urllib.parse.urlencode({"name": city_clean, "count": 1, "language": "en", "format": "json"})
        res = _fetch_json(f"https://geocoding-api.open-meteo.com/v1/search?{qs}")
        rows = res.get("results") or []
        if rows:
            r = rows[0]
            sub = r.get("admin1") or r.get("country") or ""
            suffix = f", {sub}" if sub and sub.lower() != str(r.get("name", "")).lower() else ""
            loc = {
                "key": cache_key,
                "name": f"{r.get('name', city_clean)}{suffix}",
                "lat": float(r["latitude"]),
                "lon": float(r["longitude"]),
            }
        elif peek:
            raise ValueError(f"City not found: '{city_clean}'")
    else:
        for url in ("https://get.geojs.io/v1/ip/geo.json", "https://ipapi.co/json/"):
            try:
                g = _fetch_json(url, timeout=6.0)
                lat = g.get("latitude")
                lon = g.get("longitude")
                if lat is not None and lon is not None:
                    cname = g.get("city") or "Local"
                    reg = g.get("region_code") or g.get("region") or ""
                    loc = {
                        "key": cache_key,
                        "name": f"{cname}, {reg}".strip(", "),
                        "lat": float(lat),
                        "lon": float(lon),
                    }
                    break
            except Exception:
                continue

    if not loc:
        # Sensible Pacific Northwest fallback if offline/blocked
        loc = {"key": cache_key, "name": "Seattle, WA", "lat": 47.6062, "lon": -122.3321}

    if not peek:
        try:
            CACHE_DIR.mkdir(parents=True, exist_ok=True)
            GEO_CACHE.write_text(json.dumps(loc), encoding="utf-8")
        except Exception:
            pass
    return loc


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--city", default="")
    parser.add_argument("--units", default="imperial", choices=("imperial", "metric"))
    parser.add_argument("--peek", action="store_true", help="Lookup city without updating cached default location")
    args = parser.parse_args()

    try:
        loc = _resolve_location(args.city, peek=args.peek)
        temp_unit = "fahrenheit" if args.units == "imperial" else "celsius"
        wind_unit = "mph" if args.units == "imperial" else "kmh"
        precip_unit = "inch" if args.units == "imperial" else "mm"
        deg_sym = "°F" if args.units == "imperial" else "°C"
        wind_sym = "mph" if args.units == "imperial" else "km/h"
        precip_sym = "in" if args.units == "imperial" else "mm"

        qs = urllib.parse.urlencode(
            {
                "latitude": loc["lat"],
                "longitude": loc["lon"],
                "current": "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m",
                "hourly": "temperature_2m",
                "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max",
                "temperature_unit": temp_unit,
                "wind_speed_unit": wind_unit,
                "precipitation_unit": precip_unit,
                "timezone": "auto",
                "forecast_days": 10,
            }
        )
        data = _fetch_json(f"https://api.open-meteo.com/v1/forecast?{qs}")
        cur = data.get("current", {})
        wcode = int(cur.get("weather_code", 0))
        is_day = int(cur.get("is_day", 1)) == 1
        desc, icon = WMO_DESC.get(wcode, ("Clear", "sun"))
        if icon == "sun" and not is_day:
            icon = "moon"

        # Next 24 hours temperature sparkline
        hourly_temps = [round(float(x), 1) for x in (data.get("hourly", {}).get("temperature_2m") or [])[:24]]
        h_min = min(hourly_temps) - 2 if hourly_temps else 0
        h_max = max(hourly_temps) + 2 if hourly_temps else 100

        # 5-day forecast
        daily = data.get("daily", {})
        d_times = daily.get("time") or []
        d_codes = daily.get("weather_code") or []
        d_max = daily.get("temperature_2m_max") or []
        d_min = daily.get("temperature_2m_min") or []
        d_pop = daily.get("precipitation_probability_max") or []
        d_psum = daily.get("precipitation_sum") or []
        d_wind = daily.get("wind_speed_10m_max") or []

        forecast = []
        for i in range(min(10, len(d_times))):
            dt_obj = datetime.strptime(d_times[i], "%Y-%m-%d")
            day_lbl = "Today" if i == 0 else dt_obj.strftime("%a")
            short_date = dt_obj.strftime("%-m/%-d")
            full_day = ("Today, " if i == 0 else dt_obj.strftime("%A, ")) + dt_obj.strftime("%b %-d")
            d_desc, d_icon = WMO_DESC.get(int(d_codes[i]) if i < len(d_codes) else 0, ("Clear", "sun"))
            p_val = float(d_psum[i]) if i < len(d_psum) and d_psum[i] is not None else 0.0
            p_text = (f"{p_val:.2f} {precip_sym}" if precip_sym == "in" else f"{p_val:.1f} {precip_sym}") if p_val > 0.005 else ""
            w_val = round(float(d_wind[i])) if i < len(d_wind) and d_wind[i] is not None else 0
            forecast.append(
                {
                    "day": day_lbl,
                    "shortDate": short_date,
                    "fullDay": full_day,
                    "condition": d_desc,
                    "icon": d_icon,
                    "high": round(float(d_max[i])) if i < len(d_max) else 0,
                    "low": round(float(d_min[i])) if i < len(d_min) else 0,
                    "pop": int(d_pop[i]) if i < len(d_pop) and d_pop[i] is not None else 0,
                    "precipText": p_text,
                    "windMax": w_val,
                }
            )

        out = {
            "ok": True,
            "location": loc["name"],
            "updatedLocal": datetime.now().strftime("%H:%M"),
            "temp": round(float(cur.get("temperature_2m", 0))),
            "feelsLike": round(float(cur.get("apparent_temperature", 0))),
            "humidity": int(cur.get("relative_humidity_2m", 0)),
            "wind": round(float(cur.get("wind_speed_10m", 0))),
            "degSym": deg_sym,
            "windSym": wind_sym,
            "condition": desc,
            "icon": icon,
            "hourly": hourly_temps,
            "hourlyMin": h_min,
            "hourlyMax": h_max,
            "forecast": forecast,
        }
        print(json.dumps(out, separators=(",", ":")))
        return 0
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, separators=(",", ":")))
        return 0


if __name__ == "__main__":
    sys.exit(main())
