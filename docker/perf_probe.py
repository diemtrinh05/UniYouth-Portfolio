"""Reproducible loopback-only HTTP benchmark for the isolated performance stack."""

import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from http.client import HTTPConnection
from http.cookiejar import CookieJar
import json
import math
from statistics import mean
from time import perf_counter
from urllib.parse import urlencode
from urllib.request import HTTPCookieProcessor, build_opener

from perf_lab import ENV
from smoke_upgrade import LoginForm


@dataclass(frozen=True)
class Route:
    label: str
    port: int
    path: str
    auth: dict


def request(conn, route):
    start = perf_counter()
    try:
        conn.request("GET", route.path, headers=route.auth)
        res = conn.getresponse()
        body = res.read()
        return (perf_counter() - start) * 1000, res.status == 200 and bool(body), body
    except OSError:
        return (perf_counter() - start) * 1000, False, b""


def login(code, password):
    conn = HTTPConnection("127.0.0.1", 15160, timeout=8)
    try:
        conn.request("POST", "/api/auth/login", json.dumps({"code": code, "password": password}),
                     {"Content-Type": "application/json"})
        res = conn.getresponse()
        if res.status != 200:
            raise RuntimeError(f"Lab API login failed with HTTP {res.status}")
        return {"Authorization": "Bearer " + json.load(res)["data"]["token"]}
    finally:
        conn.close()


def web_cookie(password):
    jar = CookieJar()
    browser = build_opener(HTTPCookieProcessor(jar))
    address = "http://127.0.0.1:15036/Account/Login"
    parser = LoginForm()
    with browser.open(address, timeout=8) as response:
        parser.feed(response.read().decode("utf-8"))
    if not parser.token:
        raise RuntimeError("Lab Web login form did not have an antiforgery token")
    body = urlencode({"Code": "LOCALADMIN", "Password": password, "__RequestVerificationToken": parser.token})
    with browser.open(address, body.encode(), timeout=8) as response:
        response.read()
    return {"Cookie": "; ".join(f"{cookie.name}={cookie.value}" for cookie in jar)}


def percentile(values, p):
    return round(values[math.ceil(len(values) * p) - 1], 2) if values else None


def measure(routes, workers, seconds):
    deadline = perf_counter() + seconds
    def worker(index):
        conns = {port: HTTPConnection("127.0.0.1", port, timeout=8)
                 for port in {route.port for route in routes}}
        samples = []
        try:
            while perf_counter() < deadline:
                route = routes[index % len(routes)]
                elapsed, ok, _ = request(conns[route.port], route)
                samples.append((route.label, elapsed, ok))
                if not ok:
                    break
                index += 1
        finally:
            for conn in conns.values():
                conn.close()
        return samples

    start = perf_counter()
    with ThreadPoolExecutor(max_workers=workers) as pool:
        outcomes = [item for result in pool.map(worker, range(workers)) for item in result]
    wall = perf_counter() - start
    metrics = defaultdict(list)
    errors = defaultdict(int)
    for label, elapsed, ok in outcomes:
        if ok:
            metrics[label].append(elapsed)
        else:
            errors[label] += 1
    data = {}
    for label in {route.label for route in routes} | {"all"}:
        values = sorted(value for entries in metrics.values() for value in entries) if label == "all" else sorted(metrics[label])
        data[label] = {"success": len(values), "errors": sum(errors.values()) if label == "all" else errors[label],
                       "rps": round(len(values) / wall, 2),
                       "mean_ms": round(mean(values), 2) if values else None,
                       **{f"p{int(p * 100)}_ms": percentile(values, p) for p in (0.5, 0.95, 0.99)}}
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--event", required=True, type=int)
    parser.add_argument("--workers", nargs="+", type=int, choices=(10, 25, 50, 100, 200), default=(10, 25, 50))
    parser.add_argument("--seconds", type=int, choices=(3, 5, 8, 10), default=5)
    parser.add_argument("--runs", type=int, choices=(2, 3), default=3)
    parser.add_argument("--scenario", choices=("snapshot", "mixed"), default="snapshot")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    if len(args.workers) > 5 or args.event < 1:
        parser.error("A positive event ID and at most five load tiers are required")
    settings = dict(line.split("=", 1) for line in ENV.read_text().splitlines() if "=" in line)
    snapshot = Route("snapshot", 15036, f"/Attendance/Snapshot?eventId={args.event}",
                     web_cookie(settings["PERF_ADMIN_PASSWORD"]))
    routes = [snapshot]
    if args.scenario == "mixed":
        admin = login("LOCALADMIN", settings["PERF_ADMIN_PASSWORD"])
        member = login("PERF-1", settings["PERF_MEMBER_PASSWORD"])
        routes.extend([
            Route("statistics", 15160, f"/api/events/{args.event}/attendance-stats", admin),
            Route("history", 15160, "/api/attendance/my-history?pageSize=10", member),
            Route("events", 15160, "/api/events?pageSize=10", member),
        ])
    conn = HTTPConnection("127.0.0.1", 15036, timeout=8)
    try:
        _, ok, body = request(conn, snapshot)
        if not ok or not {"totalRegistrations", "validAttendances", "invalidAttendances"} <= json.loads(body).keys():
            raise RuntimeError("Expected a real lab snapshot")
        data = json.loads(body)
        print(json.dumps({"fixture": {key: data[key] for key in
                         ("totalRegistrations", "validAttendances", "invalidAttendances")}}), flush=True)
    finally:
        conn.close()
    if args.verify_only:
        return
    for workers in args.workers:
        for repeat in range(1, args.runs + 1):
            warm = measure(routes, workers, 2)
            if warm["all"]["errors"]:
                raise SystemExit("Stopped after warm-up errors")
            result = measure(routes, workers, args.seconds)
            print(json.dumps({"scenario": args.scenario, "workers": workers,
                              "run": repeat, "seconds": args.seconds, "metrics": result},
                             sort_keys=True), flush=True)
            aggregate = result["all"]
            if aggregate["errors"] or (aggregate["p95_ms"] or 0) > 1500:
                raise SystemExit("Stopped after HTTP errors or p95 above 1.5 seconds")


if __name__ == "__main__":
    main()
