"""Review common credential patterns without printing matched values."""
import argparse
import re
import subprocess
from pathlib import Path

MAX_TEXT_BYTES = 3_000_000
PATTERNS = {
    "private key block": rb"-----BEGIN (?:RSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY-----\s+[A-Za-z0-9+/=\r\n]{128,}-----END",
    "GitHub token": rb"\b(?:gh[pousr]_[A-Za-z0-9_]{30,}|github_pat_[A-Za-z0-9_]{45,})",
    "AWS access key": rb"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b",
    "Google API key format (review configuration)": rb"\bAIza[0-9A-Za-z_-]{35}\b",
    "encoded biometric fixture (review consent)": rb'"(?:imageBase64|embeddingBase64)"\s*:\s*"[A-Za-z0-9+/=]{1000,}',
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--include-untracked", action="store_true")
    parser.add_argument("--directory", type=Path, help="Scan a source snapshot without Git history.")
    args = parser.parse_args()
    if args.directory:
        root = args.directory.resolve(strict=True)
        files = [p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file()]
    else:
        root = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"],
                                           text=True).strip())
        command = ["git", "ls-files", "-z", "-c"]
        if args.include_untracked:
            command.extend(["-o", "--exclude-standard"])
        files = subprocess.check_output(command, cwd=root).decode("utf-8", "replace").split("\0")
    reviewed = 0
    blocking = False
    for name in sorted(set(files)):
        path = root / name
        if not name or not path.is_file():
            continue
        if name.startswith("backend-api/scripts/cloudflared/") and path.name.endswith(".config.yml"):
            print("Excluded private tunnel configuration: backend-api/scripts/cloudflared/<private-tunnel-config>.config.yml")
            blocking = True
        historical_data = (
            name.startswith("backend-api/DatabaseScripts/")
            and (path.name.startswith("UniYouth") or "_Seed_" in path.name)
        )
        if historical_data:
            print(f"Historical data dump or seed (publication review): {name}")
            blocking = True
        if (
            path.name in {"google-services.json", "GoogleService-Info.plist", "key.properties"}
            or (path.name.startswith(".env") and path.name != ".env.example")
            or path.name.startswith("service-account") or "firebase-adminsdk" in path.name
            or name.startswith("backend-api/services/face-service/sample-")
            or any(part in {".git", "private-fixtures", "private-uploads", "uploads", "__pycache__", ".dart_tool"}
                   for part in Path(name).parts)
            or path.suffix.lower() in {".apk", ".aab", ".bak", ".mdf", ".ldf", ".jks", ".keystore", ".pfx", ".p12", ".pem", ".key", ".log", ".pyc", ".zip", ".db", ".sqlite", ".sqlite3", ".h5", ".keras", ".onnx", ".tflite", ".pt", ".pth"}
        ):
            print(f"Excluded configuration or artifact: {name}")
            blocking = True
        if path.stat().st_size > MAX_TEXT_BYTES:
            continue
        content = path.read_bytes()
        if content.startswith((b"\xff\xfe", b"\xfe\xff")):
            content = content.decode("utf-16", errors="replace").encode("utf-8")
        elif b"\0" in content:
            continue
        reviewed += 1
        if path.suffix.lower() == ".sql" and (
            re.search(rb"\$2[aby]\$\d\d\$[a-zA-Z0-9./]{53}", content)
            or re.search(rb"0x[0-9a-fA-F]{1000,}", content)
        ):
            print(f"Historical credential or biometric SQL literal: {name}")
            blocking = True
        for label, pattern in PATTERNS.items():
            if re.search(pattern, content):
                print(f"{label}: {name}")
                blocking = True
    print(f"Reviewed {reviewed} text files up to {MAX_TEXT_BYTES} bytes.")
    return int(blocking)


if __name__ == "__main__":
    raise SystemExit(main())
