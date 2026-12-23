"""Check server-rendered UniYouth Admin routes with the local demo fixtures."""

from html import unescape
from http.cookiejar import CookieJar
import json
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPCookieProcessor, Request, build_opener, urlopen

from smoke_upgrade import LoginForm


def main():
    dotenv = Path(__file__).resolve().parents[1] / ".env"
    settings = dict(
        line.split("=", 1)
        for line in dotenv.read_text(encoding="utf-8-sig").splitlines()
        if "=" in line and not line.lstrip().startswith("#")
    )
    admin_url = f"http://127.0.0.1:{int(settings.get('ADMIN_PORT', '5036'))}"
    api_url = f"http://127.0.0.1:{int(settings.get('API_PORT', '5160'))}"
    password = settings["UNIYOUTH_DEMO_ADMIN_PASSWORD"]
    browser = build_opener(HTTPCookieProcessor(CookieJar()))

    def read(path, marker, *, redirect_to=None, status=200):
        req = Request(admin_url + path, headers={"Accept": "text/html"})
        try:
            response = browser.open(req, timeout=30)
        except HTTPError as error:
            response = error
        with response:
            assert response.status == status, path
            actual_path = urlsplit(response.url).path.lower()
            assert actual_path == urlsplit(redirect_to or path).path.lower(), path
            html = response.read().decode("utf-8")
            assert marker in html, path
            suffix = f" redirects to {redirect_to}" if redirect_to else ""
            print(f"PASS {urlsplit(path).path}{suffix}", flush=True)
            return html

    unauth = read("/Account/Login", 'id="loginForm"')
    read("/Attendance/Snapshot?eventId=1", 'id="loginForm"', redirect_to="/Account/Login")
    read("/Account/ForgotPassword", "auth-flow-card")
    read("/Account/VerifyResetOtp", "auth-flow-card", redirect_to="/Account/ForgotPassword")
    read("/Account/ResetPassword", "auth-flow-card", redirect_to="/Account/ForgotPassword")
    read("/ui-smoke-missing-page", "pageErrorTitle", status=404)
    read("/Home/Error", "pageErrorTitle", status=500)
    login = LoginForm()
    login.feed(unauth)
    assert login.token
    fields = {"Code": "LOCALADMIN", "Password": password, "__RequestVerificationToken": login.token}
    with browser.open(admin_url + "/Account/Login", urlencode(fields).encode(), timeout=30) as response:
        assert 'uy-workspace' in response.read().decode("utf-8")

    auth = Request(
        api_url + "/api/Auth/login",
        data=json.dumps({"code": "LOCALADMIN", "password": password}).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urlopen(auth, timeout=30) as response:
        session = json.load(response)["data"]

    def query(path):
        req = Request(api_url + path, headers={"Authorization": f"Bearer {session['token']}"})
        with urlopen(req, timeout=30) as response:
            data = json.load(response)["data"]
            return data.get("items", []) if isinstance(data, dict) else data

    dashboard = unescape(read("/", "eventsChartData"))
    assert "Tài khoản trong hệ thống" in dashboard
    assert "Tăng 12%" not in dashboard
    for path, marker in (
        ("/Events", "filterForm"),
        ("/Events/Create", 'method="post"'),
        ("/EventTypes", "uy-workspace"),
        ("/LocationPresets", "uy-workspace"),
        ("/Reports", "workspace-filter"),
        ("/Reports/BiometricTelemetry", "uy-workspace"),
        ("/Profile", "uy-workspace"),
        ("/Users", "uy-workspace"),
        ("/Notifications", "uy-workspace"),
        ("/support-chat", "uy-workspace"),
        ("/Account/AccessDenied", "auth-status-card"),
    ):
        read(path, marker)

    user_id = session["user"]["userId"]
    read(f"/Users/Detail/{user_id}", "uy-workspace")
    read(f"/Users/EditProfile/{user_id}", "uy-workspace")

    events = query("/api/events/admin?pageSize=1")
    if events:
        event_id = events[0]["eventId"]
        read(f"/Events/Details/{event_id}", "uy-workspace")
        read(f"/Events/Edit/{event_id}", "uy-workspace")
        for path in ("/EventImages", "/EventPoints", "/Registration", "/QrCodes", "/Attendance"):
            read(f"{path}?eventId={event_id}", "uy-workspace")
        read(f"/Attendance?eventId={event_id}", "data-attendance-monitor")
        with browser.open(f"{admin_url}/Attendance/Snapshot?eventId={event_id}", timeout=30) as response:
            assert response.status == 200
            assert "no-store" in response.headers.get("Cache-Control", "")
            snapshot = json.load(response)
        stats_req = Request(f"{api_url}/api/events/{event_id}/attendance-stats",
                            headers={"Authorization": f"Bearer {session['token']}"})
        with urlopen(stats_req, timeout=30) as response:
            expected_stats = json.load(response)["data"]
        for key in ("totalRegistrations", "validAttendances", "invalidAttendances", "attendanceRate"):
            assert snapshot[key] == expected_stats[key], key
        assert isinstance(snapshot["isOngoing"], bool)
        assert "eventStatus" in expected_stats
        assert snapshot["isOngoing"] == (expected_stats["eventStatus"] == 2)
        print("PASS Admin attendance snapshot and API/SQL figures", flush=True)
        read(f"/Reports/Detail?eventId={event_id}", "uy-workspace")
    else:
        print("NOT TESTED: event detail, edit, registration, attendance, QR, images, points and event report need demo events")

    conversations = query("/api/support-chat/conversations?pageSize=1")
    if conversations:
        read(f"/support-chat/{conversations[0]['conversationId']}", "uy-workspace")
    else:
        print("NOT TESTED: chat detail needs an existing demo conversation")

    presets = query("/api/admin/location-presets?pageSize=1")
    if presets:
        read(f"/LocationPresets/Edit/{presets[0]['locationPresetId']}", "uy-workspace")
    else:
        print("NOT TESTED: location preset edit needs an existing demo preset")


if __name__ == "__main__":
    main()
