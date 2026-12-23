"""Bounded read-only latency and concurrency probe for the local Compose demo."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from http.cookiejar import CookieJar
import json
import math
from pathlib import Path
from statistics import mean
from time import perf_counter
from urllib.parse import urlencode
from urllib.request import HTTPCookieProcessor, Request, build_opener

from smoke_upgrade import LoginForm


def percentile(samples, fraction):
    return samples[max(0, math.ceil(len(samples) * fraction) - 1)]


def measure(request, concurrency, repeats):
    def timed_request(_):
        start = perf_counter()
        try:
            trial = Request(request.full_url, headers=dict(request.header_items()))
            with client.open(trial, timeout=8) as response:
                response.read()
            success = response.status == 200 and response.headers.get_content_type() == "application/json"
        except (OSError, ValueError):
            success = False
        return (perf_counter() - start) * 1000, success

    client = build_opener()
    wall_start = perf_counter()
    with ThreadPoolExecutor(max_workers=concurrency) as workers:
        results = list(workers.map(timed_request, range(concurrency * repeats)))
    duration = perf_counter() - wall_start
    samples = sorted(elapsed for elapsed, success in results if success)
    errors = len(results) - len(samples)
    print(json.dumps({
        "concurrency": concurrency, "requests": len(results), "errors": errors,
        "average_ms": round(mean(samples), 2) if samples else None,
        **{f"p{int(p*100)}_ms": round(percentile(samples, p), 2) if samples else None
           for p in (0.5, 0.95, 0.99)},
        "success_rps": round(len(samples)/duration, 2),
    }), flush=True)
    return errors == 0 and percentile(samples, 0.95) <= 1000


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--event-id", type=int, required=True)
    parser.add_argument("--tiers", type=int, nargs="+", choices=(1, 10, 25, 50), default=(1, 10, 25))
    args = parser.parse_args()
    if args.event_id < 1 or len(args.tiers) > 4:
        parser.error("Provide a positive demo event ID and at most four tiers.")
    env_path = Path(__file__).resolve().parents[1] / ".env"
    env = dict(line.split("=", 1) for line in env_path.read_text(encoding="utf-8-sig").splitlines()
               if "=" in line and not line.lstrip().startswith("#"))
    admin = f"http://127.0.0.1:{int(env.get('ADMIN_PORT', '5036'))}"
    jar = CookieJar()
    browser = build_opener(HTTPCookieProcessor(jar))
    login_form = LoginForm()
    with browser.open(admin + "/Account/Login", timeout=10) as response:
        login_form.feed(response.read().decode("utf-8"))
    assert login_form.token, "Admin login form must expose an antiforgery token."
    body = urlencode({"Code": "LOCALADMIN", "Password": env["UNIYOUTH_DEMO_ADMIN_PASSWORD"],
                      "__RequestVerificationToken": login_form.token}).encode()
    with browser.open(admin + "/Account/Login", body, timeout=10) as response:
        response.read()
    snapshot = Request(admin + "/Attendance/Snapshot?" + urlencode({"eventId": args.event_id}))
    jar.add_cookie_header(snapshot)
    with browser.open(snapshot, timeout=10) as response:
        assert "attendanceRate" in json.load(response), "Expected a real attendance snapshot."
    for workers in args.tiers:
        if not measure(snapshot, workers, 20 if workers == 1 else 4):
            raise SystemExit("Stopped after an HTTP error or a p95 above one second.")


if __name__ == "__main__":
    main()
