# Final-stage changes and Git review

The original HEAD remains historical commit on main. The working tree contains earlier upgrades as well as final polish. No changes were staged, committed, pushed, or reset by this stage.

## Final-stage scope
- backend-api/UniYouth.Api/Application/Services/AuthService.cs
- backend-api/UniYouth.Api/Infrastructure/Data/UniYouthDbContext.PasswordResetTokens.cs
- backend-api/UniYouth.Api.Tests/RefreshTokenConcurrencyTests.cs
- mobile-app/lib/core/network/auth_token_provider.dart
- mobile-app/lib/core/network/interceptors/auth_interceptor.dart
- mobile-app/lib/core/network/app_dio.dart
- mobile-app/lib/data/repositories/auth/auth_login_repository.dart
- mobile-app/lib/data/repositories/auth/auth_session_lifecycle_repository.dart
- mobile-app/lib/data/repositories/auth/auth_bootstrap_repository_impl.dart
- mobile-app/lib/data/repositories/auth/secure_auth_session_repository.dart
- mobile-app/lib/presentation/app/uniyouth_app.dart
- mobile-app/lib/presentation/app/providers/app_foundation_providers.dart
- mobile-app/test/core/network/auth_interceptor_test.dart
- mobile-app/test/data/repositories/auth/session_lifecycle_test.dart
- mobile-app/pubspec.lock (SDK-imposed transitive pins)
- docker/smoke_redesign.cjs
- docker/smoke_upgrade.py (concurrent server rotation regression)
- docker/check_secret_patterns.py
- .gitignore
- .github/workflows/quality.yml
- README.md, FINAL_PRODUCT_REVIEW.md, GITHUB_READINESS_REPORT.md
- docs/ARCHITECTURE.md, docs/BUSINESS_LOGIC.md, docs/TESTING.md, docs/SECURITY.md, docs/THIRD_PARTY_REVIEW.md, docs/PORTFOLIO.md, docs/DEMO.md, docs/README_LEGACY.md, docs/INTERVIEW_GUIDE.md, docs/PERFORMANCE.md, docs/DEVELOPMENT_GUIDE.md
- docs/archive/, docs/screenshots/final/, docs/FINAL_CHANGESET.md

The release APK is ignored under mobile-app/build/feedback/apk. It should be treated as an internal QA binary until release/signing, data and ownership requirements are resolved.

## Review commands (read-only)

```bash
git status --short --untracked-files=all
git diff --stat
git diff --check
git diff -- mobile-app/lib/core/network mobile-app/lib/data/repositories/auth
git diff -- README.md FINAL_PRODUCT_REVIEW.md
python docker/check_secret_patterns.py --include-untracked
```

Some earlier additions are untracked and therefore absent from git diff. Inspect them with an editor or git status. Do not stage the entire tree indiscriminately: the secret review identifies tracked inherited files requiring owner-approved cleanup of both working tree and intended public history. A clean public copy or history remediation must be explicitly authorized. Once blockers are resolved, review the intended staged content with git diff --cached and validate publication-safety before committing or pushing.

## Public release preparation

The original working tree adds publication ignore rules, directory scanning in `docker/check_secret_patterns.py`, `docker/prepare_public_snapshot.py`, the Flutter SDK notice and publication documentation. The separately generated copy excludes private historical fixtures, provider configuration and unverified optional assets, and makes Face Service opt-in. Original data and Git history remain in place. Business rules and product UI are unchanged. No Git commit, tag or push was performed.
