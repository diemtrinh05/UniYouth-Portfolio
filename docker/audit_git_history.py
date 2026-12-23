"""Read-only Git snapshot audit. Report locations and categories, never matched values."""
import argparse
from collections import defaultdict
from pathlib import PurePosixPath
import re
import subprocess

from check_secret_patterns import PATTERNS


BINARY_EXTENSIONS = {
    ".apk", ".aab", ".bak", ".mdf", ".ldf", ".jks", ".keystore", ".pfx",
    ".p12", ".pem", ".key", ".log", ".pyc", ".zip", ".db", ".sqlite",
    ".sqlite3", ".h5", ".keras", ".onnx", ".tflite", ".pt", ".pth",
}
EMAIL = re.compile(rb"[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
BCRYPT = re.compile(rb"\$2[aby]\$\d\d\$[A-Za-z0-9./]{53}")
HEX = re.compile(rb"0x[0-9a-fA-F]{1000,}")
SECRET_SETTING = re.compile(
    rb'(?im)^\s*"(?:Key|SecretKey|ApiKey|Password|ClientSecret|RefreshToken|PrivateKey|'
    rb'PrivateKeyPath|ConnectionString|UniYouth)"\s*:\s*"([^"\r\n]+)"'
)
PLACEHOLDER = re.compile(rb"(?i)(?:YOUR_|REPLACE|CHANGE_ME|example|placeholder|<[^>]+>|\$\{)")
OTHER_CREDENTIALS = {
    "JWT-shaped token": rb"\beyJ[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{20,}\b",
    "Slack token": rb"\bxox[baprs]-[A-Za-z0-9-]{20,}\b",
    "Stripe live key": rb"\b(?:sk|rk)_live_[A-Za-z0-9]{16,}\b",
}
CONNECTION_PASSWORD = re.compile(
    rb"(?i)\b(?:server|data source|host)\s*=[^\r\n]{1,400};\s*(?:password|pwd)\s*=\s*([^;\r\n\"']+)"
)


def non_test_email(data):
    for email in EMAIL.findall(data):
        domain = email.rsplit(b"@", 1)[-1].lower()
        if domain not in {b"example.com", b"example.org", b"example.net"} and not domain.endswith(
            (b".invalid", b".example", b".test", b".local")
        ):
            return True
    return False


def git(*args):
    return subprocess.check_output(["git", *args])


def snapshots(refs):
    commits = set()
    direct_trees = set()
    for ref in refs:
        target = git("rev-parse", f"{ref}^{{}}").decode().strip()
        kind = git("cat-file", "-t", target).decode().strip()
        if kind == "commit":
            commits.update(git("rev-list", target).decode().splitlines())
        elif kind == "tree":
            direct_trees.add(target)
        else:
            raise RuntimeError(f"Unsupported direct ref object type: {kind}")
    return commits, direct_trees


def path_categories(path):
    file = PurePosixPath(path)
    if path.startswith("backend-api/DatabaseScripts/") and (
        file.name.startswith("UniYouth") or "_Seed_" in file.name
    ):
        yield "historical SQL data dump or seed"
    if path.startswith("backend-api/services/face-service/sample-"):
        yield "biometric fixture path"
    if (file.name in {"google-services.json", "GoogleService-Info.plist", "key.properties"}
            or file.name.startswith("service-account") or "firebase-adminsdk" in file.name
            or (file.name.startswith(".env") and file.name != ".env.example")):
        yield "provider or runtime configuration"
    if path.startswith("backend-api/scripts/cloudflared/") and file.name.endswith(".config.yml"):
        yield "private tunnel configuration and credential-file reference"
    if file.suffix.lower() in BINARY_EXTENSIONS:
        yield "private/redistribution artifact path"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", action="append", help="Repeat to audit specified refs; default all local refs.")
    args = parser.parse_args()
    refs = args.ref or git("for-each-ref", "--format=%(refname)").decode().splitlines()
    commits, trees = snapshots(refs)
    paths_by_blob = defaultdict(set)
    findings = defaultdict(set)
    messages = [(f"commit {commit[:12]} message", "commit", commit) for commit in sorted(commits)]
    for ref in refs:
        if git("cat-file", "-t", ref).strip() == b"tag":
            messages.append((f"annotated tag {ref} message", "tag", ref))
    for location, kind, target in messages:
        _, _, message = git("cat-file", kind, target).partition(b"\n\n")
        for category, pattern in {**PATTERNS, **OTHER_CREDENTIALS}.items():
            if re.search(pattern, message):
                findings[location].add(category)
        if non_test_email(message):
            findings[location].add("contact email candidate (review consent)")
    for revision in sorted(commits | trees):
        for entry in git("ls-tree", "-r", "-z", revision).split(b"\0"):
            if not entry:
                continue
            metadata, raw_path = entry.split(b"\t", 1)
            _, kind, oid = metadata.decode().split()
            if kind != "blob":
                continue
            path = raw_path.decode("utf-8", "replace")
            paths_by_blob[oid].add(path)
            for category in path_categories(path):
                findings[path].add(category)

    text_count = binary_count = utf16_count = 0
    with subprocess.Popen(["git", "cat-file", "--batch"], stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE) as process:
        for oid, paths in sorted(paths_by_blob.items()):
            process.stdin.write((oid + "\n").encode())
            process.stdin.flush()
            header = process.stdout.readline().split()
            if len(header) != 3 or header[1] != b"blob":
                raise RuntimeError("Unexpected Git batch response")
            data = process.stdout.read(int(header[2]))
            process.stdout.read(1)
            if data.startswith((b"\xff\xfe", b"\xfe\xff")):
                data = data.decode("utf-16", errors="replace").encode("utf-8")
                utf16_count += 1
            elif b"\0" in data:
                binary_count += 1
                continue
            text_count += 1
            for path in paths:
                for category, pattern in {**PATTERNS, **OTHER_CREDENTIALS}.items():
                    if re.search(pattern, data):
                        findings[path].add(category)
                if any(not PLACEHOLDER.search(value) and b"{" not in value
                       for value in CONNECTION_PASSWORD.findall(data)):
                    findings[path].add("connection password candidate")
                if path.lower().endswith(".sql"):
                    if non_test_email(data):
                        findings[path].add("non-test email-like SQL value")
                    for category, pattern in (("BCrypt SQL value", BCRYPT), ("long hexadecimal SQL value", HEX)):
                        if pattern.search(data):
                            findings[path].add(category)
                if path in {"README.md", "backend-api/UniYouth.Api/Program.cs"} and non_test_email(data):
                    findings[path].add("contact email candidate (review consent)")
                if PurePosixPath(path).name.startswith("appsettings"):
                    if any(not PLACEHOLDER.search(match) for match in SECRET_SETTING.findall(data)):
                        findings[path].add("nonempty credential-setting candidate")
        process.stdin.close()
        if process.wait() != 0:
            raise RuntimeError("Git batch scan failed")

    print(f"Refs: {len(refs)}; commits: {len(commits)}; direct trees: {len(trees)}")
    print(f"Unique blobs: {len(paths_by_blob)}; text: {text_count}; UTF-16: {utf16_count}; binary: {binary_count}")
    print(f"Flagged paths: {len(findings)} (heuristic review; may include examples)")
    for path, categories in sorted(findings.items()):
        display = path
        if "private tunnel configuration and credential-file reference" in categories:
            display = "backend-api/scripts/cloudflared/<private-tunnel-config>.config.yml"
        print(f"{display}: {'; '.join(sorted(categories))}")
    return int(bool(findings))


if __name__ == "__main__":
    raise SystemExit(main())
