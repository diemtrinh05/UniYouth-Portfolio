"""Run upgrade smoke tests against the local Docker demo database."""

import argparse
import base64
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from html.parser import HTMLParser
from http.cookiejar import CookieJar
import json
from pathlib import Path
import time
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import HTTPCookieProcessor, Request, build_opener, urlopen
from uuid import uuid4


PNG = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/"
    "x8AAwMCAO+X2uoAAAAASUVORK5CYII="
)


class LoginForm(HTMLParser):
    token = None

    def handle_starttag(self, tag, attrs):
        fields = dict(attrs)
        if tag == "input" and fields.get("name") == "__RequestVerificationToken":
            self.token = fields["value"]


def request(base, path, *, method="GET", token=None, body=None, content_type=None,
            expected=(200,), opener=urlopen):
    headers = {}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if isinstance(body, dict):
        body = json.dumps(body).encode()
        content_type = "application/json"
    if content_type:
        headers["Content-Type"] = content_type
    try:
        response = opener(Request(base + path, body, headers, method=method), timeout=45)
    except HTTPError as error:
        response = error
    with response:
        status = response.code
        contents = response.read()
        if status not in expected:
            route = path.partition("?")[0]
            raise AssertionError(f"{method} {route}: HTTP {status}, expected {expected}")
        return status, contents, response.headers


def api(path, **options):
    return request(API, path, **options)


def data(path, **options):
    return json.loads(api(path, **options)[1])["data"]


def login(code, password):
    return data("/api/auth/login", method="POST", body={"code": code, "password": password})


def verify_refresh(session):
    refresh = {"refreshToken": session["refreshToken"]}
    def rotate(_):
        return api("/api/auth/refresh", method="POST", body=refresh, expected=(200, 401))

    with ThreadPoolExecutor(max_workers=2) as workers:
        results = list(workers.map(rotate, range(2)))
    assert sorted(result[0] for result in results) == [200, 401]
    rotated = json.loads(next(result[1] for result in results if result[0] == 200))["data"]
    assert rotated["refreshToken"] != session["refreshToken"]
    api("/api/users/me", token=rotated["token"])
    api("/api/auth/refresh", method="POST", body=refresh, expected=(401,))
    revoke = {"refreshToken": rotated["refreshToken"]}
    api("/api/auth/revoke", method="POST", body=revoke)
    api("/api/auth/refresh", method="POST", body=revoke, expected=(401,))
    print("PASS concurrent refresh rotation, replay refusal and logout revocation", flush=True)


def create_member(admin, position_id):
    code = "SMK" + uuid4().hex[:12].upper()
    data("/api/admin/users", method="POST", token=admin, expected=(200, 201), body={
        "code": code,
        "fullName": "Upgrade smoke member",
        "email": f"{code.lower()}@uniyouth.invalid",
        "positionId": position_id,
        "roles": ["DoanVien"],
    })
    return login(code, code)


@contextmanager
def chat_hub(token):
    hub = "/hubs/support-chat"
    _, response, _ = api(f"{hub}/negotiate?negotiateVersion=1", method="POST", token=token)
    connection = urlencode({"id": json.loads(response)["connectionToken"]})
    path = f"{hub}?{connection}"
    separator = b"\x1e"
    api(path, token=token)
    try:
        api(path, token=token, method="POST",
            body=json.dumps({"protocol": "json", "version": 1}).encode() + separator)
        _, handshake, _ = api(path, token=token)
        assert json.loads(handshake.split(separator)[0]) == {}
        def send(message):
            api(path, token=token, method="POST", body=json.dumps(message).encode() + separator)

        def receive():
            _, response, _ = api(path, token=token)
            return [json.loads(frame) for frame in response.split(separator) if frame]

        yield send, receive
    finally:
        api(path, method="DELETE", token=token, expected=(202,))


def join_conversation(hub, conversation_id):
    send, receive = hub
    send({"type": 1, "invocationId": "1", "target": "JoinConversation",
          "arguments": [conversation_id]})
    completion = next(item for item in receive() if item.get("invocationId") == "1")
    return "error" not in completion


def verify_chat(admin_password, owner, other, label):
    created = data("/api/support-chat/conversations", method="POST", token=owner,
                   expected=(200, 201), body={"subject": label, "content": "First message"})
    path = f"/api/support-chat/conversations/{created['conversationId']}"
    data(f"{path}/messages", method="POST", token=owner, body={"content": "Second message"})
    boundary = "UniYouthSmokeBoundary"
    multipart = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"File\"; "
        'filename="fixture.png"\r\nContent-Type: image/png\r\n\r\n'
    ).encode()
    suffix = f"\r\n--{boundary}--\r\n".encode()
    upload = dict(method="POST", token=owner, content_type=f"multipart/form-data; boundary={boundary}")
    api(f"{path}/attachments", body=multipart + b"invalid image" + suffix, expected=(400,), **upload)
    evidence = data(f"{path}/attachments", body=multipart + PNG + suffix, **upload)
    download = evidence["attachmentUrl"]
    assert download == f"{path}/messages/{evidence['messageId']}/attachment"
    _, binary, headers = api(download, token=owner)
    assert binary == PNG and "no-store" in headers["Cache-Control"]
    assert headers["X-Content-Type-Options"] == "nosniff"
    api(download, expected=(401,))
    api(download, token=other, expected=(403,))
    api(f"{path}/messages", token=other, expected=(403,))
    recent = data(f"{path}/messages?newestFirst=true&pageSize=2", token=owner)["items"]
    anchor = recent[-1]["messageId"]
    older = data(f"{path}/messages?newestFirst=true&pageSize=2&beforeMessageId={anchor}",
                 token=owner)["items"]
    assert len(recent) == 2 and recent[0]["messageId"] == evidence["messageId"]
    assert len(older) == 1 and older[0]["messageId"] < anchor
    original = data(f"{path}/messages?pageSize=2", token=owner)["items"]
    assert [item["messageId"] for item in original] == [older[0]["messageId"], anchor]
    print("PASS chat upload, permission, private download and pagination", flush=True)
    with chat_hub(other) as other_hub:
        assert not join_conversation(other_hub, created["conversationId"])
    with chat_hub(owner) as owner_hub:
        assert join_conversation(owner_hub, created["conversationId"])
        message = data(f"{path}/messages", method="POST", token=owner,
                       body={"content": "Realtime fixture"})
        targets = [item["arguments"][0] for item in owner_hub[1]()
                   if item.get("target") == "support_message_created"]
        assert [item["messageId"] for item in targets] == [message["messageId"]]
    print("PASS SignalR scoped join and delivery of a new message", flush=True)

    opener = build_opener(HTTPCookieProcessor(CookieJar())).open
    form = LoginForm()
    _, html, _ = request(ADMIN, "/Account/Login", opener=opener)
    form.feed(html.decode())
    assert form.token
    credentials = urlencode({"Code": "LOCALADMIN", "Password": admin_password,
                             "__RequestVerificationToken": form.token})
    request(ADMIN, "/Account/Login", method="POST", body=credentials.encode(),
            content_type="application/x-www-form-urlencoded", opener=opener)
    admin_chat = f"/support-chat/{created['conversationId']}"
    _, html, _ = request(ADMIN, admin_chat, opener=opener)
    assert label.encode() in html and b"Second message" in html
    _, binary, _ = request(ADMIN, f"{admin_chat}/attachments/{evidence['messageId']}",
                           opener=opener)
    assert binary == PNG
    print("PASS Admin antiforgery login, rendered conversation and protected download", flush=True)


def verify_attendance(admin, members, label):
    event_type = next(item for item in data("/api/event-types", token=admin)
                      if item["typeName"] == "Demo activity")
    now = datetime.now(timezone(timedelta(hours=7))).replace(tzinfo=None, microsecond=0)
    start = now + timedelta(seconds=35)
    end = start + timedelta(minutes=12)
    event = data("/api/events", method="POST", token=admin, expected=(200, 201), body={
        "eventName": label, "startTime": start.isoformat(), "endTime": end.isoformat(),
        "registrationDeadline": (start - timedelta(seconds=5)).isoformat(),
        "status": 1, "eventTypeId": event_type["typeId"], "locationName": "Synthetic location",
        "latitude": 10.0, "longitude": 106.0, "allowRadius": 100,
    })
    event_id = event["eventId"]
    for member in members:
        api(f"/api/events/{event_id}/register", method="POST", token=member, expected=(200, 201))
    qr = data(f"/api/events/{event_id}/qrcode", method="POST", token=admin, expected=(201,),
              body={"validFrom": start.isoformat(), "validUntil": end.isoformat(), "scanLimit": 1})
    probe = {"qrToken": f"  {qr['qrToken']}  ", "latitude": 10.0, "longitude": 106.0}
    deadline = time.monotonic() + 135
    while time.monotonic() < deadline:
        status, _, _ = api("/api/attendance/checkin/requirements", method="POST",
                           token=members[0], body=probe, expected=(200, 400))
        if status == 200:
            break
        time.sleep(3)
    else:
        raise AssertionError("The event did not become ready for check-in")

    def check_in(member):
        return api("/api/attendance/checkin", method="POST", token=member, body=probe,
                   expected=(200, 201, 400))[0]

    with ThreadPoolExecutor(max_workers=2) as pool:
        statuses = list(pool.map(check_in, members))
    assert sum(status in (200, 201) for status in statuses) == 1 and statuses.count(400) == 1
    winner = next(member for member, status in zip(members, statuses) if status in (200, 201))
    api("/api/attendance/my-history", token=winner)
    api(f"/api/events/{event_id}/attendance-stats", token=winner, expected=(403,))
    filter_query = urlencode({"q": label, "pageSize": 1})
    report = data(f"/api/events/all/attendance-stats?{filter_query}", token=admin)
    assert report["summary"]["totalEvents"] == 1
    assert report["summary"]["totalRegistrations"] == 2
    assert report["summary"]["totalValidAttendances"] == 1 and len(report["items"]) == 1
    print("PASS event registration, simultaneous QR/GPS quota, history and SQL report", flush=True)


def verify_scan_budget(member):
    missing_probe = {"qrToken": "smoke-" + uuid4().hex, "latitude": 10.0, "longitude": 106.0}
    for _ in range(21):
        status, _, _ = api("/api/attendance/checkin/requirements", method="POST",
                           token=member, body=missing_probe, expected=(404, 429))
        if status == 429:
            break
    else:
        raise AssertionError("Expected requirements to stop at its rate limit")
    api("/api/attendance/checkin", method="POST", token=member, body=missing_probe, expected=(404,))
    print("PASS requirements rate limit leaves the submission budget available", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--local-demo", action="store_true",
                      help="Confirm creating persistent synthetic fixtures in the demo DB.")
    mode.add_argument("--perf-lab", action="store_true",
                      help="Use the isolated performance lab with synthetic credentials.")
    args = parser.parse_args()
    if args.perf_lab:
        from perf_lab import ENV
        dotenv = ENV
    else:
        dotenv = Path(__file__).resolve().parents[1] / ".env"
    settings = dict(line.split("=", 1) for line in dotenv.read_text(encoding="utf-8-sig").splitlines()
                    if line.strip() and not line.lstrip().startswith("#") and "=" in line)
    global API, ADMIN
    API = "http://127.0.0.1:" + ("15160" if args.perf_lab else str(int(settings.get("API_PORT", "5160"))))
    ADMIN = "http://127.0.0.1:" + ("15036" if args.perf_lab else str(int(settings.get("ADMIN_PORT", "5036"))))
    api("/health/ready")
    admin_password = settings["PERF_ADMIN_PASSWORD" if args.perf_lab else "UNIYOUTH_DEMO_ADMIN_PASSWORD"]
    admin = login("LOCALADMIN", admin_password)["token"]
    position = next(item for item in data("/api/positions", token=admin)
                    if item["positionCode"] == "LOCAL_DEMO_MEMBER")
    owner, other = [create_member(admin, position["positionId"]) for _ in range(2)]
    label = "Upgrade smoke " + uuid4().hex[:10]
    print("PASS login and creation of two demo members", flush=True)
    verify_chat(admin_password, owner["token"], other["token"], label)
    verify_scan_budget(other["token"])
    verify_attendance(admin, [owner["token"], other["token"]], label)
    verify_refresh(owner)
    api(f"/api/admin/users/{other['user']['userId']}/status", method="PUT", token=admin,
        body={"status": 0}, expected=(200, 204))
    api("/api/users/me", token=other["token"], expected=(401,))
    print("PASS old access token rejected after disabling the synthetic user", flush=True)


if __name__ == "__main__":
    main()
