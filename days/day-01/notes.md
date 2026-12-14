# Day 1 notes: Docker part

Registry: Docker Hub (sruthi2294)
Date: 2026-12-14

## Image before and after

**Before (starter Dockerfile):**

```
docker build -t claimdesk:before .
docker images
```

- `claimdesk:before` size: **1.75GB** (content size 456MB)

```
IMAGE              ID             DISK USAGE   CONTENT SIZE   EXTRA
claimdesk:before   ba45e7b18bf0        1.75GB         456MB   U
```

**After (fixed Dockerfile):** rewritten as a multi-stage build on `python:3.12-slim` — build stage installs `requirements.txt` into `/install`, final stage copies only the packages and the `app/` and `scripts/` code, runs as non-root user `appuser`, adds a `HEALTHCHECK` against `/health`, and a `.dockerignore` excludes `.git`, `tests/`, `k8s/`, `__pycache__/`, `*.pyc`.

```
docker build -t claimdesk:day1 .
docker images
```

- `claimdesk:day1` size: **290MB** (content size 68.9MB)

```
IMAGE              ID             DISK USAGE   CONTENT SIZE   EXTRA
claimdesk:day1     8765a13f4bb4         290MB        68.9MB
```

- Difference: **SMALLER** than `claimdesk:before` because the multi-stage build on `python:3.12-slim` drops build tools, apt cache and pip cache — only runtime wheels and app code land in the final image (1.75GB → 290MB).

**User it runs as:**

```
docker run --rm claimdesk:day1 whoami
```

- Output: `appuser` (does not say `root` — it runs as `appuser` because of `USER appuser`)

## Image in the registry

Pushed to **Docker Hub** (not Artifact Registry — gcloud/Artifact Registry wasn't used):

```
docker tag claimdesk:day1 sruthi2294/claimdesk:day1
docker push sruthi2294/claimdesk:day1
```

- Push finished with digest: `sha256:8765a13f4bb4b79dee3af4c0d439781ba2b85da80851046362a4e00dfca82bf2`
- Verify:

```
docker buildx imagetools inspect sruthi2294/claimdesk:day1
```

```
Name:      docker.io/sruthi2294/claimdesk:day1
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:8765a13f4bb4b79dee3af4c0d439781ba2b85da80851046362a4e00dfca82bf2
```
