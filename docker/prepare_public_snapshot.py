"""Create a review copy from the working tree, without copying Git history or local data."""
import argparse
import re
import shutil
import subprocess
from pathlib import Path

ROOT_FILES = {".gitignore", ".env.example", "compose.yaml", "compose.perf.yaml",
              "README.md", "CHANGELOG.md", "DOCKER_GUIDE.md", "PUBLICATION_CHECKLIST.md",
              "GITHUB_READINESS_REPORT.md", "FINAL_PRODUCT_REVIEW.md"}
DOCS = {"API.md", "ARCHITECTURE.md", "BUSINESS_LOGIC.md", "DATABASE.md", "DEMO.md",
        "DEVELOPMENT_GUIDE.md", "INTERVIEW_GUIDE.md", "PERFORMANCE.md", "PORTFOLIO.md",
        "SECURITY.md", "TESTING.md", "THIRD_PARTY_REVIEW.md", "FINAL_CHANGESET.md"}
MEDIA = {"web-dashboard.png", "web-events.png", "web-attendance.png", "web-report-detail.png",
         "web-correction-pending-390.png", "web-correction-reviewed-390.png",
         "flutter-device-home.png", "flutter-device-points.png", "flutter-device-analytics.png",
         "flutter-device-login.png", "flutter-analytics-widget-390.png",
         "flutter-analytics-widget-scrolled-390.png", "final-web-demo.webm",
         "android-emulator-restart-blocked.png"}
PRIVATE_EXTENSIONS = {".apk", ".aab", ".bak", ".mdf", ".ldf", ".jks", ".keystore",
                      ".pfx", ".p12", ".pem", ".key", ".log", ".pyc", ".zip", ".db",
                      ".sqlite", ".sqlite3", ".tmp", ".user", ".suo", ".h5", ".keras", ".onnx",
                      ".tflite", ".pt", ".pth"}


def include(name: str) -> bool:
    path = Path(name)
    parts = path.parts
    if path.suffix.lower() in PRIVATE_EXTENSIONS:
        return False
    if any(part in {".git", ".dart_tool", ".gradle", ".idea", "build", "bin", "obj",
                    "__pycache__", "private-fixtures", "private-uploads", "uploads"}
           for part in parts):
        return False
    if path.name in {"google-services.json", "GoogleService-Info.plist", "key.properties",
                     "local.properties", "get-pip.py", "favicon.ico"}:
        return False
    if path.name.startswith(".env") and path.name != ".env.example":
        return False
    if path.name.startswith("service-account") or "firebase-adminsdk" in path.name:
        return False
    if len(parts) == 1:
        return name in ROOT_FILES
    if parts[0] == "docs":
        return ((len(parts) == 2 and path.name in DOCS) or
                name == "docs/notices/Flutter-SDK-LICENSE.txt" or
                (parts[:3] == ("docs", "screenshots", "final") and path.name in MEDIA))
    if name.startswith("backend-api/DatabaseScripts/"):
        # The independently verified DDL in docker/schema-v4.sql replaces old data dumps.
        return not (path.name.startswith("UniYouth") or "_Seed_" in path.name)
    if name.startswith("backend-api/services/face-service/sample-"):
        return False
    if name.startswith("backend-api/scripts/"):
        return False
    if parts[0] == "mobile-app":
        return parts[1] not in {"ios", "macos", "linux", "windows", "web", ".vscode"}
    if parts[0] == "docker":
        return path.name not in {"compose.staging.override.yaml", "nginx.staging.example.conf"}
    return parts[0] in {"backend-api", "web-admin", ".github"}


def strip_missing_local_links(snapshot: Path) -> None:
    pattern = re.compile(r"(!?)\[([^\]\r\n]+)\]\(([^)\r\n]+)\)")
    for file in snapshot.rglob("*.md"):
        if "wwwroot" in file.parts:
            continue
        content = file.read_text(encoding="utf-8-sig", errors="strict")

        def replace(match):
            link = match.group(3)
            target = link.split("#", 1)[0]
            if not target or re.match(r"[a-zA-Z][a-zA-Z0-9+.-]*:", target):
                return match.group(0)
            if (file.parent / target).exists():
                return match.group(0)
            return f"{match.group(2)} (historical local reference)"

        updated = pattern.sub(replace, content)
        if updated != content:
            file.write_text(updated, encoding="utf-8")


def omit_private_history_plan(snapshot: Path, prior_commits: list[str]) -> None:
    """Keep recovery instructions and old object IDs in the private review copy."""
    checklist = snapshot / "PUBLICATION_CHECKLIST.md"
    if checklist.is_file():
        content = checklist.read_text(encoding="utf-8-sig")
        marker = "## 9. Rà soát repository GitHub hiện có"
        if marker in content:
            before, _, plan = content.partition(marker)
            before = before.replace("Kế hoạch cập nhật repo hiện có ở mục 9–13.",
                                     "Kết quả kiểm tra ứng viên mới ở mục 9.")
            test_marker = "### Kiểm thử ứng viên mới"
            _, _, test_results = plan.partition(test_marker)
            test_results = test_results.partition("## 10.")[0].strip()
            checkout_summary = (
                "## 9. Existing repository update\n\n"
                "The owner selected the existing UniYouth repository. Sensitive legacy history "
                "requires separately approved remediation before publication. The private operator "
                "checklist retains the backup, commit mapping and update instructions.\n\n"
            )
            if test_results:
                checkout_summary += test_marker + "\n\n" + test_results + "\n"
            checklist.write_text(before.rstrip() + "\n\n" + checkout_summary, encoding="utf-8")
    readiness = snapshot / "GITHUB_READINESS_REPORT.md"
    if readiness.is_file():
        content = readiness.read_text(encoding="utf-8-sig")
        content = content.replace(
            "[PUBLICATION_CHECKLIST.md](PUBLICATION_CHECKLIST.md), sections 9–13, for findings, backup and ref-impact plan, proposed commands and owner decisions.",
            "[PUBLICATION_CHECKLIST.md](PUBLICATION_CHECKLIST.md) for verification status; private operational details remain with the owner."
        )
        readiness.write_text(content, encoding="utf-8")

    # Old object IDs can point directly to historical sensitive material on Git hosting.
    # Preserve prose attribution and source links while removing those lookup hints.
    if not prior_commits:
        return
    identifiers = {oid[:length] for oid in prior_commits for length in range(7, len(oid) + 1)}
    pattern = re.compile(r"(?<![0-9a-f])(?:" + "|".join(sorted(identifiers, key=len, reverse=True))
                         + r")(?![0-9a-f])", re.IGNORECASE)
    for file in snapshot.rglob("*.md"):
        if "wwwroot" in file.parts:
            continue
        content = file.read_text(encoding="utf-8-sig")
        updated = pattern.sub("historical commit", content)
        if updated != content:
            file.write_text(updated, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    root = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"],
                                       text=True).strip()).resolve()
    destination = args.destination.resolve()
    if destination == root or destination.is_relative_to(root):
        parser.error("Destination must be outside the source repository.")
    if destination.exists():
        parser.error("Destination already exists; choose a new directory.")
    paths = subprocess.check_output(
        ["git", "ls-files", "-c", "-o", "--exclude-standard", "-z"], cwd=root,
    ).decode("utf-8").split("\0")
    destination.mkdir(parents=True)
    copied = 0
    for name in sorted(set(paths)):
        if not name or not include(name):
            continue
        source = root / name
        if not source.is_file() or source.is_symlink():
            continue
        output = destination / name
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, output)
        copied += 1
    compose = destination / "compose.yaml"
    compose_text = compose.read_text(encoding="utf-8-sig")
    marker = "  face-service:\n"
    if marker not in compose_text:
        raise RuntimeError("Expected face-service entry in Compose configuration.")
    compose.write_text(compose_text.replace(marker, marker + '    profiles: ["face"]\n', 1),
                       encoding="utf-8")
    program = destination / "backend-api/UniYouth.Api/Program.cs"
    program_text = program.read_text(encoding="utf-8-sig")
    program_text, substitutions = re.subn(
        r'(?m)(Name = "UniYouth Team"),\s*\n\s*Email = "[^"]+"',
        r"\1", program_text, count=1,
    )
    if substitutions != 1:
        raise RuntimeError("Expected reviewed Swagger contact metadata.")
    program.write_text(program_text, encoding="utf-8")
    commits = subprocess.check_output(["git", "rev-list", "HEAD"], cwd=root, text=True).splitlines()
    omit_private_history_plan(destination, commits)
    strip_missing_local_links(destination)
    print(f"Created {copied} files in {destination}. No Git history copied.")


if __name__ == "__main__":
    main()
