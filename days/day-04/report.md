# Day 4 field report: ClaimDesk on Kubernetes — updates, rollbacks, scaling, self-healing

Fill this in with your own words and hand it in as `days/day-04/report.md` in your fork. Write it for Ramesh's team at Meridian Mutual: they know their business, but they did not watch you work. Every claim must come from your own terminal output or a screenshot in `screenshots/`.

**Rules:** plain words first · explain a technical term the first time you use it · never include passwords · you must be able to explain every sentence without AI.

---

## 1. Summary for Ramesh (4 to 6 lines)

Answer his questions: "Can you ship a new version without downtime?" "If it breaks, how fast can you undo it?" "What happens when a copy of the app dies?" Say how you know (screenshot names).

> _Your summary here._

## 2. What I did

### Task 1–2: two versions of the app on Docker Hub

- **The one code change for v2 (own words, see `git diff`):**
- **The visible difference (screenshot `Task-1&2.png` / Task-3 shots):** v1 returned `...` and v2 returned `...`
- **Why image tags made this possible:**

### Task 3: v1 deployed on the cluster

- **What holds the database password, and why not the manifest file:**
- **The chain that keeps the app running (Deployment → ReplicaSet → Pods → Service), in one sentence:**
- **Evidence:** 2/2 pods, Service port 80→8000, claim created (`Task-3.png`, `Task-3.1.png`, `Task-3.2.png`)

### Task 4: rolling update v1 → v2

- **What the "Waiting for deployment..." lines showed me (one or two lines):**
- **What `kubectl get rs` showed during/after (screenshot `Task-4.png`):**
- **Why the old claim was still there after the update:**

### Task 5: rollback v2 → v1

- **What one command did it, and why it was fast:**
- **Surprise in `kubectl rollout history` (screenshot `Task-5.png`):** which revisions remained and why

### Task 6: scaling 2 → 5 → 1

- **What the pods did when scaling up (`Task-6.png`):** Pending → ContainerCreating → Running means...
- **What "Completed" meant during scale-down:**
- **Which single number the scale command actually changed:**

### Task 7: self-healing, two different mechanisms

- **Pod deletion → what appeared, and how I know it was a NEW pod, not a restart (`Task-7.png`):**
- **The `/admin/crash` surprise:** restartCount stayed at 0 because ... (uvicorn `--workers 2` explanation in your own words)
- **How I made the kubelet-level restart visible (`kill 1`), and what `restartCount` / `Last State` showed:**
- **Recovery proof:**

## 3. One risk I see

One thing in this setup that could go wrong at a real client, how bad it would be, what you would check first. (Ideas to consider: no readiness/liveness probes in `app.yaml`; one Postgres pod; Secrets are only base64-encoded.)

> _Your answer here._

## 4. How I used AI

- The most useful question I asked, and what I learned:
- One thing the AI told me that I checked in my own terminal, and what I found:

## 5. One problem I hit

What you saw, what it meant, how you fixed it. (Real examples from today: read-only Docker Hub token → "insufficient scopes"; `newgrp docker` password dead-end until `usermod` + fresh SSH login; port-forward dying silently and `curl -s` hiding it.)

> _Your answer here._
