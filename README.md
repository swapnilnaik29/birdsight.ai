# birdsight.ai

**Discover. Listen. Explore.**

birdsight.ai is an India-focused winter birdwatching companion with a Flutter mobile app (`app/`), React web app (`web_app/`), FastAPI backend (`backend/`), trained ML models (`ml/`), and **AWS / LocalStack-ready infrastructure** (`infrastructure/`).

The app supports **two operating modes** controlled by `AWS_MODE`:
- **`AWS_MODE=local` (default):** Runs completely locally with SQLite, local filesystem thumbnails, local `.env` JWT secret, and synchronous in-process ML inference. **No LocalStack or AWS account required.**
- **`AWS_MODE=localstack` / `aws`:** Activates boto3 abstractions for DynamoDB, S3, SQS, SNS, EventBridge, Step Functions, Lambda, Secrets Manager, KMS, SSM, API Gateway, CloudWatch, and CloudWatch Logs.

---

## Architecture Diagram

```mermaid
flowchart LR
    Mobile["Flutter Mobile App (app/)"] --> APIGW["API Gateway (birdsight-api)"]
    Web["React Web App (web_app/)"] --> APIGW
    APIGW --> API["FastAPI Backend (EC2 / Docker)"]
    API --> DDB["DynamoDB (or SQLite local)"]
    API --> S3["S3 Storage (or local disk)"]
    API --> SM["Secrets Manager & SSM"]
    API --> SQS_I["SQS: birdsight-image-inference"]
    API --> SQS_A["SQS: birdsight-audio-inference"]
    SQS_I --> W_I["Image Worker (BioCLIP 2 + logreg)"]
    SQS_A --> W_A["Audio Worker (BirdNET 3.0 ONNX)"]
    SQS_I -. max 3 retries .-> DLQ_I["Image DLQ"]
    SQS_A -. max 3 retries .-> DLQ_A["Audio DLQ"]
    W_I --> DDB
    W_A --> DDB
    W_I --> EB["EventBridge (birdsight-events)"]
    W_A --> EB
    EB --> SNS["SNS (birdsight-ops-alerts)"]
    DLQ_I --> LMB["Lambda Event Handler"]
    DLQ_A --> LMB
    LMB --> SNS
    API --> CW["CloudWatch Metrics & Logs"]
    W_I --> CW
    W_A --> CW
```

---

## Repository Structure

```text
birdsight.ai/
├── app/                         # Flutter mobile app (Dart, Riverpod)
├── web_app/                     # React + TypeScript + Vite web app
├── backend/
│   ├── app/                     # FastAPI routes, auth, species catalog, privacy, badges
│   ├── assets/species/          # 25 bird thumbnails + credits.csv
│   ├── services/
│   │   ├── aws/                 # config, boto3 clients, secrets/SSM, telemetry, events
│   │   ├── storage/             # StorageBackend (LocalStorageBackend / S3StorageBackend)
│   │   ├── database/            # DataRepository (SQLite / DynamoDB + geohash)
│   │   └── inference/           # SQS queues, image/audio workers, Lambda handler
│   └── tests/                   # Unit + LocalStack integration tests
├── ml/                          # BioCLIP 2 + image_head.joblib & BirdNET 3.0 ONNX
├── infrastructure/
│   ├── cloudformation/          # security, storage, dynamodb, messaging, monitoring, api-gateway, main
│   ├── docker/                  # Dockerfile.backend, Dockerfile.image-worker, Dockerfile.audio-worker
│   └── localstack/init/         # 7 idempotent LocalStack initialization scripts (01–07)
├── docker-compose.yml           # Profiles: localstack, workers, full
├── .env.example                 # Full environment variable reference
└── README.md
```

---

## AWS Services & LocalStack Readiness

*(Excluded by design: Cognito, RDS, ECS, ECR, SageMaker, SES, CloudFront.)*

| Service | Resource Name | Role | LocalStack Support Status |
|---|---|---|---|
| API Gateway | `birdsight-api` | Proxy entry point to FastAPI (supports multipart) | Prepared (Community REST v1; not yet tested live) |
| Lambda | `services/inference/lambda_handler.py` | Lightweight EventBridge / DLQ alerts | Prepared (unit tested with mocks) |
| SQS | `birdsight-{image,audio}-inference` + DLQs | Async ML queues with redrive policy | Prepared (unit tested with mocks) |
| SNS | `birdsight-ops-alerts` | Worker failure & DLQ notifications | Prepared (unit tested with mocks) |
| Step Functions | `birdsight-inference-workflow` | Orchestrates async job validation & dispatch | Prepared (Community basic; not yet tested live) |
| EventBridge | `birdsight-events` | `NewSighting`, `NewDiscovery`, `InferenceCompleted`, `InferenceFailed` | Prepared (unit tested with mocks) |
| EC2 | `infrastructure/docker/*` | Deployment target for backend & ML worker containers | **Note:** Community LocalStack EC2 is mock-only; use Docker Compose locally |
| IAM | `birdsight-{backend,worker}-role-*` | Least-privilege service policies | Prepared in CloudFormation |
| Secrets Manager | `birdsight/jwt-secret` | HS256 JWT signing secret | Prepared with env fallback |
| KMS | `alias/birdsight-*` | Encryption key for Secrets Manager & S3 | Prepared (partial in Community, full in Pro) |
| S3 | `birdsight-storage` | Species images, uploads, model assets, exports | Prepared (unit tested with mocks) |
| DynamoDB | `birdsight-{users,discoveries,sightings,hear-sessions,user-badges,inference-jobs}` | App persistence + geohash GSI | Prepared (unit tested with mocks) |
| CloudFormation | `infrastructure/cloudformation/*.yaml` | Modular IaC stacks | Prepared (YAML syntax validated) |
| SSM | `/birdsight/*` | Runtime app parameters | Prepared with local defaults |
| CloudWatch | `BirdSightAI` namespace | Request, latency, failure, DLQ alarms | Prepared (no-op in local mode) |
| CloudWatch Logs | `/birdsight/{backend,image-worker,audio-worker}` | Structured JSON logs with `correlation_id` | Prepared (stdout JSON in AWS mode) |

---

## Key Architecture Flows

### Authentication
- Keeps FastAPI HS256 JWT + stdlib `scrypt` salted password hashing (no Cognito).
- In `AWS_MODE=local`, JWT secret comes from `JWT_SECRET` / `BIRDSIGHT_SECRET_KEY`.
- In `AWS_MODE=localstack|aws`, JWT secret is fetched from **Secrets Manager** (`birdsight/jwt-secret`).

### Image & Audio Inference
- **Synchronous endpoints (preserved):** `POST /api/v1/identify/image` and `POST /api/v1/identify/audio` (10-second audio limit enforced on both frontend and backend).
- **Asynchronous endpoints (new):** `POST /api/v1/identify/image/async`, `POST /api/v1/identify/audio/async` (`202 Accepted` with `job_id`), and `GET /api/v1/identify/jobs/{job_id}`.
- **Persistent Workers:** `services/inference/image_worker.py` and `services/inference/audio_worker.py` load BioCLIP 2 / BirdNET 3.0 **once at startup**, poll SQS, update job status, emit CloudWatch metrics, EventBridge events, and SNS failure alerts.

### S3 Object Key Layout
- `species/<species_code>.jpg` — 25 curated species thumbnails
- `uploads/images/<job_id>.<ext>` — user identification photos (lifecycle expiry 30 days)
- `uploads/audio/<job_id>.<ext>` — user recordings (max 10s, lifecycle expiry 30 days)
- `models/image_head.joblib` — trained 25-class LogisticRegression head
- `exports/` — reserved for future exports

### Privacy & Wildlife Protection
- Exact GPS coordinates for the 3 sensitive species (`spoon_biled_sandpiper`, `indian_bustard`, `indian_vulture`) are **never** exposed publicly.
- In DynamoDB, sensitive sightings store `geohash_prefix = "PROTECTED"` and omit public `approx_latitude`/`approx_longitude`.
- Non-sensitive coordinates are rounded to `0.05°` (~5.5 km). Spotter identity is always anonymous.

---

## Running Locally (Mode A: No LocalStack Required)

```powershell
# 1. Backend API (SQLite + local thumbnails + live ML)
uvicorn app.main:app --host 0.0.0.0 --port 8000 --app-dir backend

# 2. Flutter Mobile App
cd app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<YOUR-LAN-IP>:8000

# 3. React Web App
cd web_app
npm install
npm run dev
```

---

## Running With LocalStack Later (Mode B)

```powershell
cp .env.example .env
# Edit .env: set AWS_MODE=localstack

# Start LocalStack (runs init scripts 01–07 automatically)
docker compose --profile localstack up -d

# Start backend + ML workers
docker compose --profile full up -d --build
```

Run LocalStack integration tests once LocalStack is up:

```powershell
$env:RUN_LOCALSTACK_TESTS="1"
$env:AWS_MODE="localstack"
$env:LOCALSTACK_ENDPOINT="http://localhost:4566"
pytest backend/tests/test_localstack_integration.py -v
```

---

## Deploying to Real AWS (Future EC2)

1. Provision stacks in `infrastructure/cloudformation/` (`security`, `storage`, `dynamodb`, `messaging`, `monitoring`, `api-gateway`, or via `main.yaml`).
2. Store the real JWT signing key in Secrets Manager (`birdsight/jwt-secret`).
3. Upload `ml/models/image_head.joblib` and `backend/assets/species/*` to S3.
4. Build and run `Dockerfile.backend`, `Dockerfile.image-worker`, and `Dockerfile.audio-worker` on EC2 instances attached to `birdsight-backend-role-*` and `birdsight-worker-role-*` with `AWS_MODE=aws` (no access keys needed).

---

## Running Tests & Validation

```powershell
# Backend unit + mocked AWS tests (LocalStack integration tests skip safely)
pytest backend/tests -v

# Flutter checks
cd app && flutter analyze && flutter test

# React web build
cd web_app && npm run build

# Docker Compose validation
docker compose config -q
```
