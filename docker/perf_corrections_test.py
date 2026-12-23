"""Exercise approval and concurrent decisions against the synthetic lab only."""

from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPConnection
import argparse
from datetime import datetime
import json

from perf_lab import ENV, sql
from perf_probe import login


def api(path, auth, method="GET", payload=None):
    conn = HTTPConnection("127.0.0.1", 15160, timeout=15)
    try:
        headers = {**auth, "Content-Type": "application/json"}
        conn.request(method, path, json.dumps(payload) if payload is not None else None, headers)
        response = conn.getresponse()
        raw = response.read()
        return response.status, json.loads(raw) if raw else {}
    finally:
        conn.close()


def verify_reviewer_scope():
    sql("UniYouthPerf", b"""
    IF DB_NAME() <> 'UniYouthPerf' THROW 50050, 'Wrong fixture database.', 1;
    DECLARE @outside int = (SELECT InstituteID FROM dbo.Institutes WHERE InstituteName='Perf scope test outside');
    IF @outside IS NULL
    BEGIN
        INSERT dbo.Institutes(InstituteName, Status) VALUES('Perf scope test outside',1);
        SET @outside = SCOPE_IDENTITY();
    END;
    DECLARE @unit int = (SELECT UnitID FROM dbo.Units WHERE UnitName='Perf scope test outside unit');
    IF @unit IS NULL
    BEGIN
        INSERT dbo.Units(UnitName,UnitType,InstituteID,Status) VALUES('Perf scope test outside unit','ChiDoan',@outside,1);
        SET @unit = SCOPE_IDENTITY();
    END;
    UPDATE uu SET UnitID=@unit
    FROM dbo.UserUnits uu JOIN dbo.Users u ON u.UserID=uu.UserID
    WHERE u.Code='PERF-22';
    INSERT dbo.UserRoles(UserID,RoleID)
    SELECT u.UserID,r.RoleID FROM dbo.Users u CROSS JOIN dbo.Roles r
    WHERE u.Code IN ('PERF-21','PERF-22','PERF-23') AND r.RoleName='CanBo'
    AND NOT EXISTS(SELECT 1 FROM dbo.UserRoles ur WHERE ur.UserID=u.UserID AND ur.RoleID=r.RoleID);
    """)
    settings = dict(line.split("=", 1) for line in ENV.read_text().splitlines() if "=" in line)
    password = settings["PERF_MEMBER_PASSWORD"]
    owner, outside, reviewer = [login(f"PERF-{n}", password) for n in (21, 22, 23)]
    history = "/api/attendance/my-history?pageSize=20"
    root = "/api/attendance/corrections"
    valid = next(item for item in api(history, owner)[1]["data"]["items"] if item["isValid"] is True)
    response, body = api(root, owner, "POST", {
        "attendanceId": valid["attendanceID"], "requestedValidity": False, "reason": "Synthetic scope test"
    })
    assert response == 201, response
    correction_id = body["data"]["id"]
    decision = {"approve": False, "response": "Scope reviewed"}
    path = f"{root}/{correction_id}/decision"
    assert api(path, owner, "POST", decision)[0] == 403
    assert api(path, outside, "POST", decision)[0] == 404
    assert not any(row["id"] == correction_id for row in api(root, outside)[1]["data"])
    assert any(row["id"] == correction_id for row in api(root, reviewer)[1]["data"])
    assert api(path, reviewer, "POST", decision)[0] == 200
    print("PASS reviewer institute scope, cross-scope denial and self-review denial", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--member", type=int, default=1)
    parser.add_argument("--reviewer-scope", action="store_true")
    args = parser.parse_args()
    if args.reviewer_scope:
        verify_reviewer_scope()
        return
    if not 1 <= args.member < 5000:
        parser.error("Choose a fresh synthetic member number.")
    member_code = f"PERF-{args.member}"
    fixture = f"""
    IF DB_NAME() <> 'UniYouthPerf' THROW 50040, 'Wrong fixture database.', 1;
    IF OBJECT_ID('dbo.AttendanceCorrections') IS NULL THROW 50041, 'Apply the lab correction schema first.', 1;
    IF EXISTS(SELECT 1 FROM dbo.AttendanceCorrections c JOIN dbo.Users u
              ON u.UserID=c.RequesterId WHERE u.Code='{member_code}')
        THROW 50042, 'Choose a fresh synthetic member fixture.', 1;
    INSERT dbo.EventPoints (EventID, RoleType, Points, CreatedDate)
    SELECT e.EventID, N'Participant', 7, GETDATE()
    FROM dbo.Events e WHERE e.EventName LIKE 'Perf session %'
    AND NOT EXISTS(SELECT 1 FROM dbo.EventPoints ep WHERE ep.EventID=e.EventID AND ep.RoleType=N'Participant');
    """
    sql("UniYouthPerf", fixture.encode())
    settings = dict(line.split("=", 1) for line in ENV.read_text().splitlines() if "=" in line)
    admin = login("LOCALADMIN", settings["PERF_ADMIN_PASSWORD"])
    member = login(member_code, settings["PERF_MEMBER_PASSWORD"])
    other = login(f"PERF-{args.member + 1}", settings["PERF_MEMBER_PASSWORD"])
    root = "/api/attendance/corrections"
    history = "/api/attendance/my-history?pageSize=20"
    status, payload = api(history, member)
    assert status == 200
    items = payload["data"]["items"]
    invalid = next(row for row in items if row["isValid"] is False)
    valid = next(row for row in items if row["isValid"] is True)

    invalid_id = invalid["attendanceID"]
    valid_id = valid["attendanceID"]
    submission = {"attendanceId": invalid_id, "requestedValidity": True, "reason": "Synthetic review"}
    assert api(root, other, "POST", submission)[0] == 404
    status, body = api(root, member, "POST", submission)
    assert status == 201, status
    correction_id = body["data"]["id"]
    assert api(root, member, "POST", submission)[0] == 409
    assert api(root, member)[0] == 403
    assert all(row["attendanceId"] != invalid_id for row in api(root + "/mine", other)[1]["data"])

    path = f"{root}/{correction_id}/decision"
    decision = {"approve": True, "response": "Synthetic review approved"}
    with ThreadPoolExecutor(max_workers=2) as workers:
        responses = list(workers.map(lambda _: api(path, admin, "POST", decision), range(2)))
    assert sorted(status for status, _ in responses) == [200, 409], [status for status, _ in responses]
    assert next(body for status, body in responses if status == 200)["data"]["updatedPoints"] == 7
    current = api(history, member)[1]["data"]["items"]
    corrected = next(row for row in current if row["attendanceID"] == invalid_id)
    assert corrected["isValid"] is True and corrected["hasAttendancePointsAwarded"] is True
    summary = api("/api/users/me/points", member)[1]["data"]
    assert summary["totalPoints"] == 7 and summary["eventsParticipated"] == 1

    status, body = api(root, member, "POST", {"attendanceId": invalid_id,
                       "requestedValidity": False, "reason": "Synthetic reduction"})
    assert status == 201
    reduction = body["data"]["id"]
    status, body = api(f"{root}/{reduction}/decision", admin, "POST", decision)
    assert status == 200 and body["data"]["updatedPoints"] == 0
    status, body = api(root, member, "POST", {"attendanceId": valid_id,
                       "requestedValidity": False, "reason": "Synthetic rejection"})
    assert status == 201
    status, _ = api(f"{root}/{body['data']['id']}/decision", admin, "POST",
                    {"approve": False, "response": "Synthetic review rejected"})
    assert status == 200
    final_rows = api(history, member)[1]["data"]["items"]
    assert next(row for row in final_rows if row["attendanceID"] == valid_id)["isValid"] is True
    restored = next(row for row in final_rows if row["attendanceID"] == invalid_id)
    assert restored["isValid"] is False and restored["hasAttendancePointsAwarded"] is False
    summary = api("/api/users/me/points", member)[1]["data"]
    assert summary["totalPoints"] == 0 and summary["eventsParticipated"] == 0
    rows = api(root + "/mine", member)[1]["data"]
    assert sorted(row["status"] for row in rows) == [1, 1, 2]
    assert all(datetime.fromisoformat(row["createdAt"]).tzinfo is not None and
               datetime.fromisoformat(row["reviewedAt"]).tzinfo is not None for row in rows)
    assert any(row["previousPoints"] == 7 and row["updatedPoints"] == 0 for row in rows)
    verify = f"""
    IF (SELECT COUNT(*) FROM dbo.AuditLogs WHERE Action='ATTENDANCE_CORRECTION_APPROVED'
        AND RecordID={invalid_id} AND OldValue IS NOT NULL) <> 2
       OR (SELECT COUNT(*) FROM dbo.AuditLogs WHERE Action='ATTENDANCE_CORRECTION_REJECTED'
        AND RecordID={valid_id}) <> 1
       THROW 50043, 'Unexpected audit totals.', 1;
    SELECT 'PASS retained audit, approval/points increase and reduction, rejection, concurrent decision and owner scope';
    """
    sql("UniYouthPerf", verify.encode())


if __name__ == "__main__":
    main()
