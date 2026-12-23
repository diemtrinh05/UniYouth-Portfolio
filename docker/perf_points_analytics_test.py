"""Exercise the annual points API against existing synthetic lab users."""
import argparse
import json
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from perf_lab import ENV
from perf_probe import login


def request_analytics(year, headers=None):
    url = f"http://127.0.0.1:15160/api/users/me/points/analytics?year={year}"
    try:
        with urlopen(Request(url, headers=headers or {}), timeout=20) as response:
            return response.status, json.load(response)["data"]
    except HTTPError as error:
        return error.code, None


def verify_analytics(data, year):
    assert data["year"] == year
    assert [month["month"] for month in data["months"]] == list(range(1, 13))
    assert data["totalPoints"] == sum(month["points"] for month in data["months"])
    assert data["totalPoints"] == sum(category["points"] for category in data["categories"])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--expect-fixture", action="store_true",
                        help="Validate the portfolio lab's +12/-4 fixture.")
    args = parser.parse_args()
    settings = dict(
        line.strip().split("=", 1)
        for line in ENV.read_text().splitlines()
        if "=" in line and not line.startswith("#")
    )
    owner = login("PERF-45", settings["PERF_MEMBER_PASSWORD"])
    other = login("PERF-46", settings["PERF_MEMBER_PASSWORD"])
    for year in (2025, 2026, 2027):
        for headers in (owner, other):
            status, data = request_analytics(year, headers)
            assert status == 200
            verify_analytics(data, year)
    assert request_analytics(1999, owner)[0] == 400
    assert request_analytics(2026)[0] == 401
    if args.expect_fixture:
        assert request_analytics(2026, owner)[1]["totalPoints"] == 8
        assert request_analytics(2026, other)[1]["totalPoints"] == 0
    print("Annual point analytics: grouping, empty years and authorization checks passed.")


if __name__ == "__main__":
    main()
