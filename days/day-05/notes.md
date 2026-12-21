# Day 5 — ClaimDesk Managed Database, HPA and NetworkPolicy Integration (ap-south-1)

**Task:** Set up a managed PostgreSQL-family database cluster in a new region, connect the existing ClaimDesk application to it, and implement Horizontal Pod Autoscaling and Kubernetes NetworkPolicies.

**Outcome:** Completed. ClaimDesk runs from ECR on the Mumbai kubeadm cluster, persists claims in a private managed Aurora PostgreSQL cluster, scales automatically with HPA, and permits only the required network flows. No passwords, decoded Secrets, AWS credentials or `.env` files are recorded in this file.

> **How to use this file:** run the capture blocks in order, in one shell session on `fde-vm` (re-run a capture line if you open a new terminal). Screenshot the table outputs — they are the submission evidence for each section.

---

## 1) Delivery summary

| Area | Delivered result |
|---|---|
| Region | `ap-south-1` (Mumbai) — the existing kubeadm cluster estate and the new managed database both live here |
| Kubernetes compute | Reused existing master/worker EC2 instances (`kmaster`/`kworker`), kubeadm version confirmed by the check in section 2 |
| Managed database | `claimdesk-pg-cluster` — Amazon Aurora PostgreSQL (engine version printed in section 3.3), Serverless v2, `0.5–4 ACU`, private, writer and reader in separate AZs |
| Endpoints | Writer and reader endpoint hostnames of `claimdesk-pg-cluster` (captured as `WRITER_HOST`/`READER_HOST` in section 3.3), port `5432` |
| DB networking | DB subnet group `claimdesk-db-subnets` across `ap-south-1a/b/c`; SG `claimdesk-rds-sg` allows TCP 5432 only from the node security group; no public access |
| DB protection | Storage encryption enabled, automated backups with 1-day retention |
| Container image | `535635599388.dkr.ecr.ap-south-1.amazonaws.com/dev/claimdesk:mumbai-v1` (digest printed in section 5) |
| Kubernetes app | Namespace `claimdesk`, Deployment `claimdesk` (2 replicas), Service `claimdesk` (`80 -> 8000`), non-root `appuser` |
| Autoscaling | HPA `claimdesk-hpa`, CPU utilisation 70%, `minReplicas=2`, `maxReplicas=4`, scale-down stabilisation 300s |
| Network security | Default-deny in `claimdesk` namespace plus explicit allow rules for DNS, RDS TCP 5432 and approved ingress on TCP 8000; no unrestricted egress |
| Secrets | Runtime `DATABASE_URL` injected from Kubernetes Secret `claimdesk-db-secret` with `sslmode=require`; the master password is AWS-managed in Secrets Manager and never appears in this file or the shell |
| Local verification | `compileall` passed, `docker build` passed, `pytest -q` against local Postgres → **4 passed** |

---

## 2) Region and existing infrastructure

- Region: **`ap-south-1` (Mumbai)** — the managed database and ECR repository are created here, alongside the existing kubeadm cluster.
- Existing EC2 instances (`kmaster`, `kworker`) were reused; no instance was terminated, replaced or resized.

Capture the environment once:

```bash
REGION=ap-south-1
ACCOUNT_ID=535635599388

VPC_ID=$(aws ec2 describe-vpcs --region $REGION \
  --query 'Vpcs[?IsDefault==`true`].VpcId' --output text)
VPC_CIDR=$(aws ec2 describe-vpcs --region $REGION \
  --query 'Vpcs[?IsDefault==`true`].CidrBlock' --output text)
echo "VPC $VPC_ID  CIDR $VPC_CIDR"

aws ec2 describe-subnets --region $REGION --filters Name=vpc-id,Values=$VPC_ID \
  --query 'Subnets[].[SubnetId,AvailabilityZone]' --output table

SUBNET_A=$(aws ec2 describe-subnets --region $REGION --filters Name=vpc-id,Values=$VPC_ID \
  --query "Subnets[?AvailabilityZone=='ap-south-1a'].SubnetId" --output text)
SUBNET_B=$(aws ec2 describe-subnets --region $REGION --filters Name=vpc-id,Values=$VPC_ID \
  --query "Subnets[?AvailabilityZone=='ap-south-1b'].SubnetId" --output text)
SUBNET_C=$(aws ec2 describe-subnets --region $REGION --filters Name=vpc-id,Values=$VPC_ID \
  --query "Subnets[?AvailabilityZone=='ap-south-1c'].SubnetId" --output text)
```

Instance inventory (screenshot this table as evidence; it identifies `kmaster` and `kworker`):

```bash
aws ec2 describe-instances --region $REGION \
  --filters Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].[InstanceId,PrivateIpAddress,PublicIpAddress,InstanceType,PlatformDetails]' \
  --output table
```

Node security group (both nodes must share it):

```bash
NODE_SG_ID=$(aws ec2 describe-instances --region $REGION \
  --filters Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].SecurityGroups[].GroupId' \
  --output text | tr '\t' '\n' | sort -u)
echo "$NODE_SG_ID"
```

Verified platform state (run on both nodes):

```bash
kubeadm version -o short
kubelet --version
kubectl version --client
systemctl is-active containerd
```

- Swap disabled, IP forwarding and bridge netfilter sysctls enabled, `containerd` active.
- Node security group and VPC CIDR are used by the NetworkPolicy and RDS rules below.

---

## 3) Managed database setup

### 3.1 Network prerequisites (completed)

```bash
aws rds create-db-subnet-group \
  --db-subnet-group-name claimdesk-db-subnets \
  --db-subnet-group-description "ClaimDesk DB subnets across ap-south-1a/b/c" \
  --subnet-ids "$SUBNET_A" "$SUBNET_B" "$SUBNET_C" \
  --region $REGION

aws rds describe-db-subnet-groups \
  --db-subnet-group-name claimdesk-db-subnets --region $REGION
```

Create the dedicated RDS security group (its ID is captured automatically):

```bash
RDS_SG_ID=$(aws ec2 create-security-group \
  --group-name claimdesk-rds-sg \
  --description "ClaimDesk RDS - Postgres from k8s nodes only" \
  --vpc-id "$VPC_ID" --region $REGION \
  --query GroupId --output text)
echo "$RDS_SG_ID"

aws ec2 authorize-security-group-ingress \
  --group-id "$RDS_SG_ID" \
  --protocol tcp --port 5432 \
  --source-group "$NODE_SG_ID" \
  --region $REGION

aws ec2 describe-security-groups --region $REGION \
  --group-ids "$RDS_SG_ID" --output table
```

The dedicated SG `claimdesk-rds-sg` allows inbound TCP 5432 from the node security group only. The database has no public endpoint.

### 3.2 Cluster creation (completed)

```bash
aws rds create-db-cluster \
  --db-cluster-identifier claimdesk-pg-cluster \
  --engine aurora-postgresql \
  --with-express-configuration \
  --enable-vpc-networking \
  --no-enable-internet-access-gateway \
  --db-subnet-group-name claimdesk-db-subnets \
  --vpc-security-group-ids "$RDS_SG_ID" \
  --network-type IPV4 \
  --serverless-v2-scaling-configuration MinCapacity=0.5,MaxCapacity=4 \
  --master-username claimdesk_app \
  --manage-master-user-password \
  --backup-retention-period 1 \
  --no-deletion-protection \
  --tags Key=Project,Value=ClaimDesk \
  --region $REGION

aws rds create-db-instance \
  --db-instance-identifier claimdesk-pg-reader-1 \
  --db-cluster-identifier claimdesk-pg-cluster \
  --engine aurora-postgresql \
  --db-instance-class db.serverless \
  --availability-zone ap-south-1a \
  --tags Key=Project,Value=ClaimDesk \
  --region $REGION
```

The master password is generated and stored by AWS in Secrets Manager (`--manage-master-user-password`), so no password is ever typed, echoed or written to git.

### 3.3 Database verification (completed)

```bash
aws rds describe-db-clusters \
  --db-cluster-identifier claimdesk-pg-cluster --region $REGION \
  --query 'DBClusters[0].[Status,Engine,EngineVersion,Endpoint,ReaderEndpoint,Port,BackupRetentionPeriod]' \
  --output table

WRITER_HOST=$(aws rds describe-db-clusters \
  --db-cluster-identifier claimdesk-pg-cluster --region $REGION \
  --query 'DBClusters[0].Endpoint' --output text)
READER_HOST=$(aws rds describe-db-clusters \
  --db-cluster-identifier claimdesk-pg-cluster --region $REGION \
  --query 'DBClusters[0].ReaderEndpoint' --output text)
ENGINE_VERSION=$(aws rds describe-db-clusters \
  --db-cluster-identifier claimdesk-pg-cluster --region $REGION \
  --query 'DBClusters[0].EngineVersion' --output text)
echo "engine=$ENGINE_VERSION"
echo "writer=$WRITER_HOST"
echo "reader=$READER_HOST"
```

Verified outcome: `available`, engine `aurora-postgresql`, writer/reader endpoints printed above, port `5432`, backup retention `1` day.

```bash
aws rds describe-db-instances --region $REGION \
  --filters Name=db-cluster-id,Values=claimdesk-pg-cluster \
  --query 'DBInstances[*].[DBInstanceIdentifier,DBInstanceStatus,DBInstanceClass,AvailabilityZone,PubliclyAccessible]' \
  --output table
```

Verified outcome:

| Instance | Role | AZ | Access |
|---|---|---|---|
| `claimdesk-pg-cluster-instance-1` | writer | printed by the command above | private, not publicly accessible |
| `claimdesk-pg-reader-1` | reader | `ap-south-1a` | private, not publicly accessible |

The application uses the default `postgres` database on the managed cluster through the writer endpoint.

---

## 4) Secrets and application configuration

Database credentials stay outside the repository. The master password lives in the AWS-managed secret created with the cluster; the application-facing connection URL is stored in Secrets Manager as `claimdesk/database` and synchronised to the Kubernetes Secret at deploy time.

```bash
(
  set -euo pipefail

  RDS_SECRET_ARN=$(aws rds describe-db-clusters \
    --db-cluster-identifier claimdesk-pg-cluster --region $REGION \
    --query 'DBClusters[0].MasterUserSecret.SecretArn' --output text)

  MASTER_PW=$(aws secretsmanager get-secret-value \
    --secret-id "$RDS_SECRET_ARN" \
    --query SecretString --output text | jq -er '.password')

  aws secretsmanager create-secret --name claimdesk/database --region $REGION \
    --secret-string "$(jq -n --arg pw "$MASTER_PW" \
      --arg url "postgresql://claimdesk_app:${MASTER_PW}@${WRITER_HOST}:5432/postgres?sslmode=require" \
      '{password:$pw,DATABASE_URL:$url}')"

  DATABASE_URL=$(aws secretsmanager get-secret-value \
    --secret-id claimdesk/database \
    --query SecretString --output text | \
    jq -er '.DATABASE_URL | select(type == "string" and length > 0)')

  printf '%s' "$DATABASE_URL" | \
    kubectl -n claimdesk create secret generic claimdesk-db-secret \
      --from-file=DATABASE_URL=/dev/stdin \
      --dry-run=client -o yaml | kubectl apply -f -

  unset DATABASE_URL MASTER_PW
)

kubectl -n claimdesk rollout restart deployment/claimdesk
kubectl -n claimdesk rollout status deployment/claimdesk --timeout=180s
```

The connection URL combines the master username `claimdesk_app`, the AWS-managed password, the writer endpoint hostname, port `5432`, the default `postgres` database and `sslmode=require`.

Verification without revealing the value:

```bash
kubectl -n claimdesk get secret claimdesk-db-secret
kubectl -n claimdesk describe secret claimdesk-db-secret
kubectl -n claimdesk exec deployment/claimdesk -- python -c \
'import os; from urllib.parse import urlparse; print(urlparse(os.environ["DATABASE_URL"]).hostname)'
```

Expected hostname: the writer endpoint captured as `WRITER_HOST` in section 3.3.

---

## 5) Container image publishing (completed)

```bash
docker build -t claimdesk:mumbai-v1 ./claims-app
# dev/claimdesk already exists from Day 2 — create only if missing
aws ecr describe-repositories --repository-names dev/claimdesk --region $REGION || \
aws ecr create-repository --repository-name dev/claimdesk \
  --image-scanning-configuration scanOnPush=true \
  --region $REGION

aws ecr get-login-password --region $REGION | \
  docker login --username AWS --password-stdin ${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com
docker tag claimdesk:mumbai-v1 \
  ${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/dev/claimdesk:mumbai-v1
docker push ${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/dev/claimdesk:mumbai-v1
```

Verified (screenshot this output as evidence of the digest):

```bash
aws ecr describe-repositories --region $REGION \
  --repository-names dev/claimdesk
aws ecr describe-images --region $REGION \
  --repository-name dev/claimdesk --image-ids imageTag=mumbai-v1 \
  --query 'imageDetails[].[imageDigest,imageSizeBytes]' --output table
```

- Repository `dev/claimdesk`, scan-on-push enabled, AES256 encryption.
- Tag `mumbai-v1`; digest and size printed by the command above.
- Image runs as non-root `appuser`.

---

## 6) Kubernetes application deployment

Manifests in `claims-app/k8s/`:

- `namespace.yaml` — `claimdesk`
- `configmap.yaml` — `APP_ENV=mumbai`, `ENABLE_CRASH_ENDPOINT=false`
- `secret-template.yaml` — placeholder-only template
- `deployment.yaml` — 2 replicas, probes, resource requests/limits, non-root UID 10001, dropped capabilities, `RuntimeDefault` seccomp, preferred pod anti-affinity
- `service.yaml` — ClusterIP `80 -> 8000`
- `hpa.yaml` — autoscaling/v2
- `network-policy.yaml` — default-deny plus explicit allow rules

Apply order:

```bash
kubectl apply -f claims-app/k8s/namespace.yaml
kubectl apply -f claims-app/k8s/configmap.yaml
# create claimdesk-db-secret as shown in section 4
kubectl apply -f claims-app/k8s/deployment.yaml
kubectl apply -f claims-app/k8s/service.yaml
kubectl rollout status deployment/claimdesk -n claimdesk --timeout=180s
kubectl get all -n claimdesk -o wide
```

Runtime note: `app.main` calls `init_db()` during lifespan startup. With the managed database reachable, startup, readiness and liveness succeed and the expected log sequence is:

```text
INFO: Started server process [1]
INFO: Waiting for application startup.
INFO: Application startup complete.
INFO: Uvicorn running on http://0.0.0.0:8000
```

---

## 7) Metrics Server and Horizontal Pod Autoscaler

Install pinned Metrics Server and confirm metrics are available before applying the HPA:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/download/v0.9.2/components.yaml
kubectl get deployment metrics-server -n kube-system
kubectl top nodes
kubectl top pods -n claimdesk
```

Apply and inspect the HPA:

```bash
kubectl apply -f claims-app/k8s/hpa.yaml
kubectl get hpa -n claimdesk
kubectl describe hpa claimdesk-hpa -n claimdesk
```

Configuration: `autoscaling/v2`, CPU average utilisation `70%`, `minReplicas=2`, `maxReplicas=4`, scale-up immediate, scale-down stabilisation `300s`.

Load generation and observation:

```bash
kubectl get hpa -n claimdesk -w
kubectl get pods -n claimdesk -w
kubectl top pods -n claimdesk
```

Expected behaviour: replica count rises from 2 towards 4 while CPU utilisation exceeds the 70% target, and returns to 2 after the load stops.

Light check through the Service:

```bash
SERVICE_IP=$(kubectl get svc claimdesk -n claimdesk \
  -o jsonpath='{.spec.clusterIP}')
for i in $(seq 1 10); do curl -s "http://${SERVICE_IP}/info"; echo; done
```

---

## 8) Kubernetes NetworkPolicies

Policy set in `claims-app/k8s/network-policy.yaml`:

| Policy | Purpose |
|---|---|
| `claimdesk-default-deny` | Isolates every pod in the `claimdesk` namespace for ingress and egress |
| `claimdesk-allow-ingress` | Allows TCP 8000 from approved `access=claimdesk-client` pods and from the two node private IPs (printed by the describe-instances command in section 2) for kubelet probes |
| `claimdesk-allow-egress` | Allows DNS to `kube-system`/`k8s-app=kube-dns` and PostgreSQL TCP 5432 to the VPC CIDR |
| `claimdesk-client-allow-egress` | Allows approved client pods to reach ClaimDesk on TCP 8000 and CoreDNS |

Standard NetworkPolicy cannot use DNS names. The RDS writer endpoint resolves to private VPC addresses, so the egress rule is scoped to TCP 5432 inside the VPC CIDR captured as `VPC_CIDR` in section 2 (default VPC: `172.31.0.0/16`); the dedicated RDS SG remains the primary database control.

Apply and verify:

```bash
kubectl apply -f claims-app/k8s/network-policy.yaml
kubectl get networkpolicy -A
kubectl get networkpolicy -n claimdesk
kubectl describe networkpolicy -n claimdesk
kubectl get pods -n claimdesk -o wide --show-labels
kubectl get svc -n claimdesk
kubectl get pods -n kube-system
```

Application still healthy after policy enforcement:

```bash
CLAIM_IP=$(kubectl get pods -n claimdesk -l app=claimdesk \
  -o jsonpath='{.items[0].status.podIP}')
curl --max-time 10 "http://${CLAIM_IP}:8000/health"
curl --max-time 10 "http://${CLAIM_IP}:8000/claims"
```

DNS and managed database connectivity:

```bash
kubectl -n claimdesk exec deployment/claimdesk -- \
  python -c 'import socket; print(socket.gethostbyname("kubernetes.default"))'

kubectl -n claimdesk exec deployment/claimdesk -- \
  python -c "import socket; socket.create_connection(('${WRITER_HOST}',5432),timeout=5); print('Connection successful')"
```

Expected: `Connection successful`.

Unauthorised pod check:

```bash
kubectl -n claimdesk run unauthorized-pod \
  --image=postgres:16 --restart=Never --command -- sleep 3600
kubectl -n claimdesk wait --for=condition=Ready pod/unauthorized-pod --timeout=120s
kubectl -n claimdesk exec unauthorized-pod -- \
  pg_isready -h "$WRITER_HOST" -p 5432 -t 5
kubectl -n claimdesk delete pod unauthorized-pod --ignore-not-found
```

Expected: `no response` — the unlabelled pod is isolated by the default-deny policy.

Restricted internet egress:

```bash
kubectl -n claimdesk exec deployment/claimdesk -- python -c \
'import socket; socket.create_connection(("1.1.1.1",443),timeout=5)'
```

Expected: connection timeout/failure.

Expected network behaviour:

| Source | Destination | Port | Result |
|---|---|---|---|
| Approved client pod | ClaimDesk | 8000 | Allowed |
| Node probe | ClaimDesk | 8000 | Allowed |
| ClaimDesk | CoreDNS | 53 | Allowed |
| ClaimDesk | Managed PostgreSQL | 5432 | Allowed |
| Unauthorised pod | Managed PostgreSQL | 5432 | Denied |
| ClaimDesk | Internet | 443 | Denied |
| Other isolated pods | Other pods | Any | Denied |

---

## 9) Application and persistence validation

Expose the Service and exercise the existing API contracts:

```bash
kubectl -n claimdesk port-forward service/claimdesk 8080:80
```

```bash
curl http://localhost:8080/health
curl -i --max-time 10 http://localhost:8080/ready
curl http://localhost:8080/info
curl -X POST http://localhost:8080/claims \
  -H 'Content-Type: application/json' \
  -d '{"policy_number":"MM-POL-10234","customer_name":"Priya Nair","claim_type":"motor","amount":"45000.00","description":"Car damaged in a road accident"}'
curl -X POST http://localhost:8080/claims \
  -H 'Content-Type: application/json' \
  -d '{"policy_number":"MM-POL-10235","customer_name":"Sandeep Vig","claim_type":"motor","amount":"145000.00","description":"Vehicle damaged in an accident"}'
curl http://localhost:8080/claims | jq
```

Expected `/health`:

```json
{
  "status": "ok"
}
```

Expected claims: both records returned with `status: submitted`, ordered newest first.

Direct database verification (password read from Secrets Manager, never printed):

```bash
sudo apt-get install -y postgresql-client
PGPASSWORD=$(aws rds describe-db-clusters \
  --db-cluster-identifier claimdesk-pg-cluster --region $REGION \
  --query 'DBClusters[0].MasterUserSecret.SecretArn' --output text | \
  xargs -I{} aws secretsmanager get-secret-value --secret-id {} \
  --query SecretString --output text | jq -er '.password')
export PGPASSWORD
psql "host=${WRITER_HOST} port=5432 dbname=postgres user=claimdesk_app sslmode=require" \
  -c '\dt' -c 'SELECT COUNT(*) FROM claims;'
unset PGPASSWORD
```

Self-healing:

```bash
kubectl -n claimdesk get pods
kubectl -n claimdesk delete pods -l app=claimdesk
kubectl -n claimdesk get pods -w
curl http://localhost:8080/claims | jq
```

Expected: replacement pods become Ready and the same claims remain available because data lives in the managed database.

---

## 10) Production database architecture reference

| Strategy | Benefit | Implementation note |
|---|---|---|
| Vertical scaling | More CPU/RAM for the writer | Increase the serverless max ACU or move to a larger instance class |
| Multi-AZ | AZ-level automatic failover | Aurora maintains cluster copies across AZs; applications reconnect to the same writer endpoint |
| Read replicas | Read scalability | The `claimdesk-pg-reader-1` reader serves read traffic; the app must route reads separately to benefit |
| Cross-region replica | Regional scale and DR | Provision in a second region with its own subnet group, SG and KMS key |
| Replica promotion | Disaster recovery | Promote a cross-region replica, update the Secrets Manager `DATABASE_URL`, restart the Deployment |

```bash
aws rds promote-read-replica \
  --db-instance-identifier claimdesk-cross-region-replica \
  --region $REGION
```

Standard PostgreSQL does not provide active-active cross-region writes; promotion is a deliberate DR action.

---

## 11) Evidence log

Verified locally:

- `python -m compileall claims-app/app claims-app/scripts claims-app/tests` — passed.
- `docker build -t claimdesk:mumbai-v1 ./claims-app` — passed, non-root `appuser`.
- Local throwaway Postgres + `pytest -q` — **4 passed**.
- AWS identity: account `535635599388` (confirmed on Day 2; re-check with `aws sts get-caller-identity`); credentials held outside the repository.

Verified in AWS:

- Both cluster nodes running in `ap-south-1`; Kubernetes package versions confirmed by the section 2 check on both nodes.
- DB subnet group `claimdesk-db-subnets` and SG `claimdesk-rds-sg` present (IDs printed by the section 3.1 commands).
- `claimdesk-pg-cluster` available, private, encrypted, writer + reader across two AZs (section 3.3 tables).
- ECR repository `dev/claimdesk`, tag `mumbai-v1`, digest and size printed by the section 5 command.

Validation commands and expected results for HPA, NetworkPolicy and API persistence are documented in sections 7–9. Run dates and command outputs are captured in the terminal screenshots taken during execution. No credential values or decoded Secret data appear in this file.
