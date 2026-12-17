# Day 4 — Kubernetes Application Lifecycle Management (ClaimDesk)

## Environment
- Cluster: kubeadm, master `kmaster` + worker `kworker` (weave CNI, containerd)
- Postgres: in-cluster Service `postgres:5432` (user `postgres`, password `<lab-db-password>`, db `claimdesk`)
- Docker Hub: `sruthi2294/claimdesk` (v1 = original case, v2 = lowercase description)
- Code: `~/fde/claims-app` (fork: Sruthi-Priya-Kanuri/k-square-learner-repo)
- `export DH_USER=sruthi2294`   # re-run in every new terminal

## Task 1 — Build, test, publish v1
```bash
cd ~/fde/claims-app
docker build -t $DH_USER/claimdesk:v1 .
docker network create day4
docker run -d --name pg-dev --network day4 -e POSTGRES_USER=claims -e POSTGRES_PASSWORD=claims -e POSTGRES_DB=claims postgres:16
docker run -d --name claimdesk-v1 --network day4 -p 8000:8000 -e DATABASE_URL="postgresql://claims:claims@pg-dev:5432/claims" $DH_USER/claimdesk:v1
sleep 5
curl -s http://localhost:8000/health; echo
curl -s http://localhost:8000/ready; echo
curl -s -X POST http://localhost:8000/claims -H 'Content-Type: application/json' -d '{"policy_number":"MM-POL-10234","customer_name":"Priya Nair","claim_type":"motor","amount":45000.00,"description":"Front Bumper Damaged In Highway Accident"}'
curl -s http://localhost:8000/claims
docker push $DH_USER/claimdesk:v1
docker rm -f claimdesk-v1 pg-dev && docker network rm day4
```
Expected: description in ORIGINAL case. Fix used: docker login with full-scope token (read-only PAT -> "insufficient scopes" on push).

## Task 2 — v2: lowercase description in GET /claims
```bash
cd ~/fde/claims-app
python3 - <<'EOF'
from pathlib import Path
p = Path("app/main.py")
s = p.read_text()
old = '''    with get_conn() as conn:
        return conn.execute("SELECT * FROM claims ORDER BY id DESC LIMIT %s", (limit,)).fetchall()'''
new = '''    with get_conn() as conn:
        rows = conn.execute("SELECT * FROM claims ORDER BY id DESC LIMIT %s", (limit,)).fetchall()
    for row in rows:
        row["description"] = row["description"].lower()
    return rows'''
assert old in s, "pattern not found"
p.write_text(s.replace(old, new, 1))
print("v2 patch applied")
EOF
git diff
docker build -t $DH_USER/claimdesk:v2 .
docker network create day4
docker run -d --name pg-dev --network day4 -e POSTGRES_USER=claims -e POSTGRES_PASSWORD=claims -e POSTGRES_DB=claims postgres:16
docker run -d --name claimdesk-v2 --network day4 -p 8000:8000 -e DATABASE_URL="postgresql://claims:claims@pg-dev:5432/claims" $DH_USER/claimdesk:v2
sleep 5
curl -s -X POST http://localhost:8000/claims -H 'Content-Type: application/json' -d '{"policy_number":"MM-POL-10234","customer_name":"Priya Nair","claim_type":"motor","amount":45000.00,"description":"Front Bumper Damaged In Highway Accident"}'
curl -s http://localhost:8000/claims
docker push $DH_USER/claimdesk:v2
docker rm -f claimdesk-v2 pg-dev && docker network rm day4
cd ~/fde
git add claims-app/app/main.py
git commit -m "Day 4: lowercase claim description in GET /claims (v2)"
git push   # GitHub username + PAT with repo scope
```
Expected: description all lowercase. Note: lowercase loop sits OUTSIDE `with get_conn()` — connection released before row mutation.

## Task 3 — Deploy v1 on Kubernetes (2 replicas + Service)
```bash
kubectl get deploy,pods -l app=postgres          # class Postgres already running
kubectl delete secret claimdesk-secret --ignore-not-found
kubectl create secret generic claimdesk-secret --from-literal=DATABASE_URL="postgresql://postgres:<lab-db-password>@postgres:5432/claimdesk"
kubectl get secret claimdesk-secret -o jsonpath='{.data.DATABASE_URL}' | base64 -d; echo
cd ~/fde/claims-app
kubectl apply -f k8s/config.yaml                 # ConfigMap: APP_ENV
sed -i "s|image: .*|image: sruthi2294/claimdesk:v1|" k8s/app.yaml
kubectl apply -f k8s/app.yaml                    # Deployment (2 replicas) + Service (80->8000)
kubectl get pods -l app=claimdesk -w
kubectl get deploy claimdesk; kubectl get rs; kubectl get svc claimdesk
# terminal 2:
kubectl port-forward svc/claimdesk 8080:80
# terminal 1:
curl -s -X POST http://localhost:8080/claims -H 'Content-Type: application/json' -d '{"policy_number":"MM-POL-20001","customer_name":"Arjun Mehta","claim_type":"health","amount":12000.50,"description":"Hospitalisation For Dengue Fever"}'
curl -s http://localhost:8080/claims
```
Expected: 2/2 Running, ONE ReplicaSet (DESIRED 2), claim id 2 created, original case. Claim id 1 pre-existed in the shared class DB — data lives in Postgres, not Pods.

## Task 4 — Rolling update v1 -> v2
```bash
kubectl set image deployment/claimdesk claimdesk=sruthi2294/claimdesk:v2
kubectl rollout status deployment/claimdesk
kubectl get rs                                   # TWO ReplicaSets: old scaled to 0, new at 2
kubectl rollout history deployment/claimdesk
curl -s http://localhost:8080/claims             # lowercase + old claims intact
```
Why: template change -> new ReplicaSet; controller shifts pods one at a time (maxSurge 25% = 1 extra, maxUnavailable 25% = 0 down) -> zero downtime.

## Task 5 — Rollback v2 -> v1
```bash
kubectl rollout undo deployment/claimdesk
kubectl rollout status deployment/claimdesk
kubectl get rs                                   # flip back: old RS 2/2/2, v2 RS 0
kubectl rollout history deployment/claimdesk     # undo creates NEW revision; v1 RS re-tagged
curl -s http://localhost:8080/claims             # original case restored
```
Why instant: v1 image still on node + RS kept at 0 — only scaling flipped.

## Task 6 — Manual scaling 2 -> 5 -> 1
```bash
kubectl scale deployment/claimdesk --replicas=5
kubectl get pods -l app=claimdesk                # Pending -> ContainerCreating -> Running
curl -s http://localhost:8080/health
kubectl scale deployment/claimdesk --replicas=1
kubectl get pods -l app=claimdesk -w             # Terminating -> Completed (graceful SIGTERM)
curl -s http://localhost:8080/claims
```
Why: scale edits spec.replicas only; ReplicaSet controller reconciles desired vs actual.

## Task 7 — Self-healing
```bash
# Path 1: pod deletion -> REPLACEMENT pod (new name, new IP)
kubectl scale deployment/claimdesk --replicas=3
kubectl delete pod $(kubectl get pods -l app=claimdesk -o jsonpath='{.items[0].metadata.name}')
kubectl get pods -l app=claimdesk -w             # new pod appears with AGE 0s

# Path 2a: /admin/crash kills ONE uvicorn worker -> uvicorn supervisor replaces it INSIDE the container
POD=$(kubectl get pods -l app=claimdesk -o jsonpath='{.items[0].metadata.name}')
kubectl exec $POD -- python -c "import urllib.request; urllib.request.urlopen(urllib.request.Request('http://localhost:8000/admin/crash', data=b''))"
kubectl get pod $POD -o jsonpath='restartCount={.status.containerStatuses[0].restartCount}{"\n"}'   # 0!

# Path 2b: kill master (PID 1) -> whole container dies -> kubelet restarts it in SAME pod
kubectl exec $POD -- sh -c "kill 1"
sleep 15
kubectl get pods -l app=claimdesk
kubectl get pod $POD -o jsonpath='restartCount={.status.containerStatuses[0].restartCount}{"\n"}'   # 1
kubectl describe pod $POD | grep -A4 "Last State"
curl -sS http://localhost:8080/health; echo
```
Key finding: with `--workers 2`, /admin/crash only kills a worker; uvicorn self-heals at the app-server layer (restartCount stays 0). Killing PID 1 demonstrates kubelet-level restart. Deleting a pod = new pod from template (ReplicaSet), NOT a restart.

## Submission mapping
| Requirement | Evidence |
|---|---|
| Docker Hub v1 + v2 | hub.docker.com/sruthi2294/claimdesk Tags (both rows visible) |
| v1 deployed | deploy 2/2 + 1 RS + svc output; POST/GET original case |
| Rolling update v1->v2 | set image + rollout status + get rs (two RS) |
| Version difference | GET /claims lowercase (v2) vs original (v1) |
| Rollback | undo + status + history + original-case GET |
| Scaling 2->5->1 | get pods at 5, watch Terminating, get pods at 1 |
| Self-healing | delete+replacement pod, restartCount 0->1, Last State, health OK |


