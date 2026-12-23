"""Provision and inspect the isolated UniYouth performance lab."""

import argparse
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
from time import perf_counter


ROOT = Path(__file__).resolve().parents[1]
ENV = Path(tempfile.gettempdir()) / "UniYouthPerf.env"
KEYS = ("PERF_SQL_PASSWORD", "PERF_APP_PASSWORD", "PERF_ADMIN_PASSWORD", "PERF_MEMBER_PASSWORD", "PERF_JWT_KEY")
COMPOSE = ["docker", "compose", "--env-file", str(ENV), "-f", str(ROOT / "compose.perf.yaml")]
SIZES = {"small": (100, 10), "medium": (1000, 10), "large": (5000, 20)}


def run(*args, content=None, overrides=None):
    env = dict(os.environ)
    for key in KEYS:
        env.pop(key, None)
    env.update(overrides or {})
    return subprocess.run([*COMPOSE, *args], cwd=ROOT, env=env, input=content,
                          check=True, timeout=200)


def sql(database, content, *variables):
    command = ('export SQLCMDPASSWORD="$MSSQL_SA_PASSWORD"; '
               'exec /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b "$@"')
    return run("exec", "-T", "sql-server", "bash", "-ec", command, "sqlcmd", "-d",
               database, *variables, content=content)


def init(size):
    if not ENV.exists():
        with ENV.open("x", encoding="ascii") as handle:
            for key in KEYS:
                value = secrets.token_urlsafe(36)
                handle.write(f"{key}={value if key != 'PERF_SQL_PASSWORD' else 'Perf8!' + value}\n")
    run("up", "-d", "--wait", "--wait-timeout", "120", "sql-server")
    run("up", "-d", "--no-deps", "db-init")
    run("wait", "db-init")
    users, sessions = SIZES[size]
    sql("UniYouthPerf", (ROOT / "docker/perf_seed.sql").read_bytes(), "-v",
        f"FixtureUsers={users}", f"FixtureSessions={sessions}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    create = sub.add_parser("init")
    create.add_argument("size", choices=SIZES)
    activate = sub.add_parser("up")
    activate.add_argument("variant", choices=("baseline", "optimized", "correction"))
    restored_group = activate.add_mutually_exclusive_group()
    restored_group.add_argument("--restored", action="store_true")
    restored_group.add_argument("--restored-corrections", action="store_true")
    sub.add_parser("stop")
    restore = sub.add_parser("restore")
    restore.add_argument("--corrections", action="store_true")
    sub.add_parser("verify")
    sub.add_parser("correction-schema")
    args = parser.parse_args()
    if args.action == "init":
        init(args.size)
    elif args.action == "up":
        database = ("UniYouthPerfRestoreCorrections" if args.restored_corrections else
                    "UniYouthPerfRestore" if args.restored else "UniYouthPerf")
        run("up", "-d", "--wait", "--wait-timeout", "120", "--no-deps", "backend-api", "web-admin",
            overrides={"PERF_API_IMAGE": f"uniyouth/backend-api:perf-{args.variant}", "PERF_DATABASE": database,
                       "PERF_WEB_IMAGE": "uniyouth/web-admin:perf-correction" if args.variant == "correction" else "uniyouth/web-admin:local"})
    elif args.action == "stop":
        run("stop")
    elif args.action == "verify":
        sql("UniYouthPerf", (ROOT / "docker/perf_verify.sql").read_bytes())
    elif args.action == "correction-schema":
        sql("UniYouthPerf", (ROOT / "backend-api/DatabaseScripts/20261217_Add_AttendanceCorrections.sql").read_bytes())
    else:
        path = ROOT / "docker/perf_restore.sql"
        start = perf_counter()
        content = path.read_bytes()
        if args.corrections:
            content = content.replace(b"UniYouthPerfRestore", b"UniYouthPerfRestoreCorrections")
            content += b"""
            IF EXISTS(SELECT * FROM UniYouthPerf.dbo.AttendanceCorrections
                EXCEPT SELECT * FROM UniYouthPerfRestoreCorrections.dbo.AttendanceCorrections)
             OR EXISTS(SELECT * FROM UniYouthPerfRestoreCorrections.dbo.AttendanceCorrections
                EXCEPT SELECT * FROM UniYouthPerf.dbo.AttendanceCorrections)
             OR EXISTS(SELECT * FROM UniYouthPerf.dbo.AuditLogs
                EXCEPT SELECT * FROM UniYouthPerfRestoreCorrections.dbo.AuditLogs)
             OR EXISTS(SELECT * FROM UniYouthPerfRestoreCorrections.dbo.AuditLogs
                EXCEPT SELECT * FROM UniYouthPerf.dbo.AuditLogs)
                THROW 50031, 'Restored correction or audit rows differ.', 1;
            SELECT COUNT_BIG(*) AS RestoredCorrections FROM UniYouthPerfRestoreCorrections.dbo.AttendanceCorrections;
            """
        sql("master", content)
        print(f"Backup, restore and database checks took {perf_counter() - start:.2f} seconds")


if __name__ == "__main__":
    main()
