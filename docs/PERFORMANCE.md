# Performance — historical benchmark evidence

The figures below are from earlier measured workloads and are retained for interview explanation. The final polish re-ran correctness and integration tests on a new synthetic Docker database; it did not re-measure the 100,000-record load benchmark.
The prior isolated UniYouthPerf database contained 100,000 synthetic attendance records. On the same local lab, the 50-worker query comparison measured p50 876.04 → 676.12 ms, p95 1244.61 → 1014.01 ms, throughput 53.04 → 70.67 req/s. Mixed 100-worker p95 remained above 2 seconds. Data, hardware and workload are local and synthetic; these figures cannot represent production users.

- Database report (historical local reference), backend report (historical local reference), load report (historical local reference), large dataset report (historical local reference).
- Restore report (historical local reference) records 100,001 attendance rows and 11 correction requests after restore.
- Face benchmark (historical local reference) tested negative input and bounded concurrency; 4 workers had 6/8 busy responses under the reported run. No consented positive biometric cohort was available.
- Flutter performance (historical local reference) records previous profile and release build evidence; 42.28 MB was the prior arm64 APK with debug signing, not the latest analytics build.

New analytics groups in SQL and transports at most 12 month buckets plus one row per category. Actual high-load latency has not been measured for that endpoint. Profile SQL query plans and Flutter rendering before adding cache or new indexes. Existing Face Service handles bounded capacity; threshold and spoof-detection tuning require evaluation data.
