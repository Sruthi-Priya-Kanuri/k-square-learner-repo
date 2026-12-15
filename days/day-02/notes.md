# Day 2 notes: run ClaimDesk on Kubernetes the way production runs

Cluster: EKS `vilas-cluster` (ap-south-1, Mumbai), 3 × t3.micro nodes, kubectl context `vilas-cluster`
Registry: Amazon ECR — `535635599388.dkr.ecr.ap-south-1.amazonaws.com/dev/claimdesk:day1`
(A working copy of the image is also on Docker Hub: `sruthi2294/claimdesk:day1`)
Date: 2026-12-15

## Kubernetes files: the 3 TODOs

1. **`k8s/config.yaml` (TODO 1):** chose a database password (letters/numbers only) and put the same value in **both** places — `POSTGRES_PASSWORD` in the Secret and the password inside `DATABASE_URL`. The two must match or the app cannot log in to the database.
2. **`k8s/app.yaml` (TODO 2):** `replicas: 1` → `replicas: 2` so one copy can fail while the other still serves.
3. **`k8s/app.yaml` (TODO 3):** replaced the placeholder image with the ECR address of my image:

```
image: 535635599388.dkr.ecr.ap-south-1.amazonaws.com/dev/claimdesk:day1
```

Checked no placeholder was left (this printed nothing):

```
grep -rn "CHANGE_ME\|YOUR_PROJECT_ID\|YOUR_ACCOUNT_ID" k8s/
```

## Deploy (settings and database first, then the app)

```
kubectl apply -f k8s/config.yaml -f k8s/postgres.yaml
kubectl apply -f k8s/app.yaml
```

Output: `configmap/claimdesk-config`, `secret/claimdesk-secret`, `deployment.apps/postgres`, `service/postgres`, `deployment.apps/claimdesk`, `service/claimdesk` created.

All 3 pods Running (each on a different node):

```
NAME                         READY   STATUS    RESTARTS   AGE   IP               NODE
claimdesk-796c4d975b-cvrp2   1/1     Running   0          20m   192.168.16.111   ip-192-168-1-129.ap-south-1.compute.internal
claimdesk-796c4d975b-j8mzk   1/1     Running   0          76m   192.168.43.84    ip-192-168-32-52.ap-south-1.compute.internal
postgres-5b8785d7fd-v7cp7    1/1     Running   0          77m   192.168.38.208   ip-192-168-51-99.ap-south-1.compute.internal
```

## Prove it works (port-forward + seed)

```
kubectl port-forward svc/claimdesk 8080:80     # window 1, stays running
curl localhost:8080/health                     # window 2
```

- `/health` → `{"status":"ok"}`
- `python3 scripts/seed.py http://localhost:8080` loaded the 4 sample claims
- `curl localhost:8080/claims` → the 4 claims (Priya Nair / motor, Arjun Mehta / health, Fatima Shaikh / property, Rahul Verma / travel)

## Test 1: delete an app pod (self-healing)

```
kubectl delete pod claimdesk-796c4d975b-cvrp2
```

Before: `cvrp2` on node `ip-192-168-1-129`. Immediately after (no action from me):

```
NAME                         READY   STATUS    RESTARTS   AGE   NODE
claimdesk-796c4d975b-c469j   1/1     Running   0          16s   ip-192-168-51-99.ap-south-1.compute.internal
claimdesk-796c4d975b-j8mzk   1/1     Running   0          78m   ip-192-168-32-52.ap-south-1.compute.internal
postgres-5b8785d7fd-v7cp7    1/1     Running   0          78m   ip-192-168-51-99.ap-south-1.compute.internal
```

**What happened:** the Deployment keeps the desired replica count (2), so the ReplicaSet noticed the missing pod and built a replacement (`c469j`) that went Running within ~16 seconds — and the scheduler placed it on a **different node** (`ip-192-168-51-99`), showing recovery is not tied to one machine. One sentence: deleting an app pod is invisible to users because Kubernetes recreates it automatically, wherever there is capacity.

## Test 2: delete the Postgres pod (data loss — the punchline)

```
kubectl delete pod postgres-5b8785d7fd-v7cp7
curl localhost:8080/claims
```

- Kubernetes replaced the Postgres pod automatically (self-healing again — but the **new pod starts empty**).
- `curl /claims` → `[]` — **all 4 claims were gone.**

**Why:** `k8s/postgres.yaml` stores data in an `emptyDir` volume — storage that lives inside the pod and is destroyed together with it. The replacement pod is a brand-new, empty database. The fix is real persistent storage (Postgres on a volume / RDS), which comes on Days 2 and 4.

## Operational notes from the session

- **Pod slots were full:** the first apply left the 2 new claimdesk pods `Pending` with the scheduler error `0/3 nodes are available: 3 Too many pods` — each t3.micro allows only a few pods and the system pods (aws-node, kube-proxy, coredns ×2, metrics-server ×2) were using 10 slots.
- Tried scaling the nodegroup 3 → 4 nodes; AWS refused with `VcpuLimitExceeded` (account vCPU limit of 8 was already used: 3 cluster nodes × 2 vCPU + management host × 2 vCPU). Scaled back to 3.
- **Fix:** scaled the duplicated system deployments down to 1 replica each — `kubectl scale deployment coredns --replicas=1 -n kube-system` and the same for `metrics-server` — freeing 2 slots. The Pending pods then scheduled, and the old (previous) claimdesk pod retired on its own once the new ones were Running (rolling update).
- A `kubectl apply` warning about a missing `last-applied-configuration` annotation was harmless: the deployment already existed and was updated in place.
