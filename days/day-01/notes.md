# Day 1 notes: Docker part

Project ID: YOUR_PROJECT_ID
Date: 2026-12-14

## Image before and after

**Before (starter Dockerfile):**

```
docker build -t claimdesk:before .
docker images
```

- `claimdesk:before` size: PASTE_SIZE_HERE

**After (fixed Dockerfile):** rewritten as a multi-stage build on `python:3.12-slim` — build stage installs `requirements.txt` into `/install`, final stage copies only the packages and the `app/` and `scripts/` code, runs as non-root user `appuser`, adds a `HEALTHCHECK` against `/health`, and a `.dockerignore` excludes `.git`, `tests/`, `k8s/`, `__pycache__/`, `*.pyc`.

```
docker build -t claimdesk:day1 .
docker images
```

- `claimdesk:day1` size: PASTE_SIZE_HERE
- Difference: SMALLER/BIGGER than `claimdesk:before` because: ONE_SENTENCE_WHY

**User it runs as:**

```
docker run --rm claimdesk:day1 whoami
```

- Output: PASTE_WHOAMI_OUTPUT (should not say `root` — it runs as `appuser` because of `USER appuser`)

## Image in the registry

```
docker tag claimdesk:day1 asia-south1-docker.pkg.dev/$(gcloud config get-value project)/claimdesk/claimdesk:day1
docker push asia-south1-docker.pkg.dev/$(gcloud config get-value project)/claimdesk/claimdesk:day1
```

- Push finished with digest: PASTE_DIGEST_HERE
- Verify: `gcloud artifacts docker images list asia-south1-docker.pkg.dev/YOUR_PROJECT_ID/claimdesk`
