# birdsight.ai

**Discover. Listen. Explore.**

*Built for **Winter Hacks** by **Swapnil Naik** and **Shashwat Upadhyay***

We built **birdsight.ai** because winter birdwatching across India is amazing—migratory cranes at Bhigwan, shovelers at Keoladeo, rollers at Pashan Lake—but beginners constantly struggle to tell species apart or figure out what they just heard in the reeds. At the same time, sharing exact locations of endangered birds online can actually harm them.

So we put together a full-stack birdwatching companion that combines **photo identification**, **bird-call detection (Hear Mode)**, a personal 25-species field guide (**Birddex**), and a **privacy-first sighting map**, backed by **AWS services running locally through LocalStack**.

---

## What It Does

- **Identify (In-App Camera & Gallery):** Take a bird photo right inside the Flutter app (automatically saved to your gallery) or upload one from the web app to identify supported Indian winter birds.
- **Hear Mode (10-second Call Detection):** Record up to 10 seconds of ambient bird calls and get separate cards for each possible species detected—each showing the bird's real photo and Birddex details.
- **Birddex (25-Species Field Guide):** Every bird has a Wikipedia-style page with description, habitat, **origin**, and **migration** details. Undiscovered cards appear in a subtle grey box while keeping the photo crisp, and species only unlock when you actually identify them from a real photo or call.
- **Explore Map (India-Wide):** Interactive **Topology** (default) and **Satellite** map with real bird thumbnails right inside the pins, a **Near Me** distance filter, 68 pre-seeded real habitat sightings across all 25 species in India, and a **Go There** button that opens Google Maps.
- **Wildlife-Safe Sightings:** You can only share a sighting from a real photo or call ID. GPS location is required (area name is optional), spotter identity stays anonymous, regular sightings keep their exact location for navigation, and sensitive/endangered species never expose exact locations publicly.
- **Badges & Profiles:** Unlock original birding badges (`First Discovery`, `Feather Collector`, `Wetland Wanderer`, `Dawn Listener`, `Field Observer`, `Quiet Steward`, `Complete Field Guide`) as you explore.

---

## System Architecture (AWS via LocalStack)

Instead of coupling everything into one big script, we separated our app like a real cloud system and ran the AWS stack locally using **LocalStack**. The Flutter mobile app and React web app talk only to our **FastAPI backend**—never directly to LocalStack or AWS credentials.

```mermaid
flowchart LR
    subgraph Clients
        Flutter["Flutter Mobile App (app/)"]
        React["React Web App (web_app/)"]
    end

    subgraph Edge_And_API
        APIGW["API Gateway (birdsight-api)"]
        API["FastAPI Backend (Docker / EC2)"]
    end

    subgraph LocalStack_AWS["AWS Services (via LocalStack)"]
        DDB["DynamoDB (6 tables + geohash GSI)"]
        S3["S3 (birdsight-storage)"]
        SM["Secrets Manager & SSM"]
        SQS_I["SQS: birdsight-image-inference"]
        SQS_A["SQS: birdsight-audio-inference"]
        DLQ["Dead-Letter Queues (image & audio)"]
        EB["EventBridge (birdsight-events)"]
        SFN["Step Functions (workflow)"]
        LMB["Lambda (event/DLQ handler)"]
        SNS["SNS (birdsight-ops-alerts)"]
        CW["CloudWatch Metrics & Logs"]
    end

    subgraph ML_Workers["Persistent ML Compute Workers"]
        W_I["Image Worker (BioCLIP 2 + logreg)"]
        W_A["Audio Worker (BirdNET 3.0 ONNX + ffmpeg)"]
    end

    Flutter --> APIGW
    React --> APIGW
    APIGW --> API
    API --> DDB
    API --> S3
    API --> SM
    API --> SQS_I
    API --> SQS_A
    API --> SFN
    SQS_I --> W_I
    SQS_A --> W_A
    SQS_I -. "after 3 retries" .-> DLQ
    SQS_A -. "after 3 retries" .-> DLQ
    DLQ --> LMB
    LMB --> SNS
    W_I --> S3
    W_A --> S3
    W_I --> DDB
    W_A --> DDB
    W_I --> EB
    W_A --> EB
    EB --> SNS
    API --> CW
    W_I --> CW
    W_A --> CW
```

### Why ML Workers Run in Separate Containers
LocalStack emulates **AWS cloud services** (S3, DynamoDB, SQS, SNS, etc.)—it doesn't execute PyTorch or ONNX models inside itself. Just like on real AWS (where EC2 GPU/CPU workers consume from SQS), we keep two persistent worker containers (`birdsight-image-worker` and `birdsight-audio-worker`) that:
1. Load **BioCLIP 2 + `image_head.joblib`** and **BirdNET 3.0 ONNX** **once at startup** (never per request).
2. Poll **LocalStack SQS** for jobs uploaded by FastAPI to **LocalStack S3**.
3. Save results into **LocalStack DynamoDB** and emit metrics/events to **CloudWatch**, **EventBridge**, and **SNS**.

---

## Async Identification Pipeline

```mermaid
sequenceDiagram
    participant App as Flutter / React App
    participant API as FastAPI Backend
    participant S3 as LocalStack S3
    participant SQS as LocalStack SQS
    participant Worker as Image / Audio Worker
    participant DDB as LocalStack DynamoDB

    App->>API: POST /api/v1/identify/{image|audio}/async
    API->>S3: Store uploaded photo / <=10s audio
    API->>DDB: Create job (status: pending)
    API->>SQS: Enqueue job with X-Correlation-ID
    API-->>App: 202 Accepted { job_id }

    loop Every 1 second
        App->>API: GET /api/v1/identify/jobs/{job_id}
        API->>DDB: Read job status
        API-->>App: pending / processing
    end

    Worker->>SQS: Receive message
    Worker->>S3: Download upload (+ model head)
    Worker->>DDB: Update status: processing
    Worker->>Worker: Run BioCLIP 2 / BirdNET 3.0
    Worker->>DDB: Save result (status: completed)
    Worker->>SQS: Delete message

    App->>API: GET /api/v1/identify/jobs/{job_id}
    API-->>App: 200 completed { species, image_url }
```

---

## How AWS Services Are Used

| Service | Resource Name | What We Use It For |
|---|---|---|
| **S3** | `birdsight-storage` | 25 bird thumbnails, user photo/audio uploads (30-day lifecycle), `image_head.joblib` |
| **DynamoDB** | `birdsight-*` (6 tables) | Users, Birddex discoveries (unique per user/species), sightings with **geohash index**, hear sessions, badges, inference jobs |
| **SQS** | `birdsight-{image,audio}-inference` + DLQs | Decouples fast API requests from heavy ML inference with retry & dead-letter handling |
| **EventBridge** | `birdsight-events` | Rules for `NewSighting`, `NewDiscovery`, `InferenceCompleted`, `InferenceFailed` |
| **SNS** | `birdsight-ops-alerts` | Operational alerts on worker failures and DLQ messages |
| **Lambda** | `services/inference/lambda_handler.py` | Lightweight handler for EventBridge and DLQ alert events (never runs BioCLIP) |
| **Step Functions** | `birdsight-inference-workflow` | Orchestration definition for validating and routing async inference jobs |
| **Secrets Manager** | `birdsight/jwt-secret` | Stores the HS256 JWT signing secret (env fallback in local mode) |
| **SSM Parameter Store** | `/birdsight/*` | Runtime config (`public_coord_precision`, `sensitive_delay_hours`) |
| **KMS** | `alias/birdsight-*` | Encryption key for Secrets Manager and S3 (SSE-KMS) |
| **IAM** | `birdsight-{backend,worker}-role-*` | Least-privilege role definitions for backend & workers |
| **API Gateway** | `birdsight-api` | Proxy REST entry point supporting multipart image/audio uploads |
| **CloudWatch & Logs** | `BirdSightAI`, `/birdsight/*` | Structured JSON logs with correlation IDs, latency/error metrics, and DLQ alarms |
| **CloudFormation** | `infrastructure/cloudformation/*.yaml` | Modular IaC templates ready for real AWS deployment |
| **EC2 (Target)** | `infrastructure/docker/*` | Production Dockerfiles ready to run independently on real EC2 instances |

*(Two operating modes via `AWS_MODE`: `localstack` uses the full AWS stack above; `local` falls back cleanly to SQLite + local disk with zero Docker/LocalStack dependency.)*

---

## ML Pipeline & Evaluation Results

- **Image Identification:** Frozen **BioCLIP 2** (`hf-hub:imageomics/bioclip-2`) L2-normalized 768-d embeddings + trained scikit-learn `LogisticRegression` head (`ml/models/image_head.joblib`).
- **Audio Identification (Hear Mode):** **BirdNET 3.0 ONNX** (`birdnet 1.7.0`) + `ffmpeg` for mobile audio conversion, enforcing a **10-second max recording length** on both frontend and backend.
- **Birddex-only Filtering:** Classification responses only surface species inside our 25-species guide (23/25 support both photo + call; `lesser_adjutant` and `indian_bustard` are photo-only).

### BioCLIP 2 Benchmark (from `ml/reports/metrics.json`)

```mermaid
xychart-beta
    title "Image Classification Accuracy (Validation vs Test)"
    x-axis ["Val Zero-Shot", "Val Trained", "Test Zero-Shot", "Test Trained", "Open-Set Reject"]
    y-axis "Score (%)" 90 --> 100
    bar [99.2, 99.2, 98.4, 100.0, 99.5]
```

| Split | Zero-Shot Top-1 | Trained Head Top-1 | Macro-F1 | Open-Set Rejection (`thr=0.95`) |
|---|---:|---:|---:|---:|
| Validation (125 known / 200 unknown) | 99.2% | 99.2% | 99.2% | 100.0% |
| Test (125 known / 200 unknown) | 98.4% | **100.0%** | **100.0%** | **99.5%** |

---

## The 25 Supported Indian Winter Bird Species

| # | Common Name | Scientific Name | Call ID | Sensitive |
|---:|---|---|---|---|
| 1 | Demoiselle Crane | *Grus virgo* | Yes | No |
| 2 | Northern Shoveler | *Spatula clypeata* | Yes | No |
| 3 | Ruddy Shelduck | *Tadorna ferruginea* | Yes | No |
| 4 | Mallard | *Anas platyrhynchos* | Yes | No |
| 5 | Common Teal | *Anas crecca* | Yes | No |
| 6 | Glossy Ibis | *Plegadis falcinellus* | Yes | No |
| 7 | Asian Openbill | *Anastomus oscitans* | Yes | No |
| 8 | Lesser Adjutant | *Leptoptilos javanicus* | Photo only | No |
| 9 | Dalmatian Pelican | *Pelecanus crispus* | Yes | No |
| 10 | Spoon-billed Sandpiper | *Calidris pygmaea* | Yes | **Protected** |
| 11 | Bar-tailed Godwit | *Limosa lapponica* | Yes | No |
| 12 | Grey Plover | *Pluvialis squatarola* | Yes | No |
| 13 | Dunlin | *Calidris alpina* | Yes | No |
| 14 | Black-necked Grebe | *Podiceps nigricollis* | Yes | No |
| 15 | Squacco Heron | *Ardeola ralloides* | Yes | No |
| 16 | Chinese Pond Heron | *Ardeola bacchus* | Yes | No |
| 17 | White-breasted Waterhen | *Amaurornis phoenicurus* | Yes | No |
| 18 | Himalayan Bluetail | *Tarsiger rufilatus* | Yes | No |
| 19 | Forest Wagtail | *Dendronanthus indicus* | Yes | No |
| 20 | Barn Swallow | *Hirundo rustica* | Yes | No |
| 21 | Eurasian Hoopoe | *Upupa epops* | Yes | No |
| 22 | Indian Roller | *Coracias benghalensis* | Yes | No |
| 23 | Green Bee-eater | *Merops orientalis* | Yes | No |
| 24 | Great Indian Bustard | *Ardeotis nigriceps* | Photo only | **Protected** |
| 25 | Indian Vulture | *Gyps indicus* | Yes | **Protected** |

---

## Tech Stack

- **Mobile App:** Flutter 3.35, Dart 3.9, Riverpod, `camera`, `gal`, `record`, `flutter_map` (Esri Topo & Satellite), `geolocator`, `url_launcher`
- **Web App:** React 18, TypeScript, Vite, Leaflet, Lucide Icons
- **Backend API:** Python 3.11, FastAPI, Uvicorn, Pydantic v2, `scrypt` + HS256 JWT, `boto3`
- **ML & Audio:** PyTorch, `open_clip_torch` (BioCLIP 2), `scikit-learn`, `birdnet` (BirdNET 3.0 ONNX), `soundfile`, `ffmpeg`
- **Cloud / Infra:** LocalStack, Docker Compose, CloudFormation, S3, DynamoDB, SQS, SNS, EventBridge, Step Functions, Lambda, Secrets Manager, KMS, SSM, IAM, API Gateway, CloudWatch

---

## Repository Structure

```text
birdsight.ai/
├── start.bat                    # One-click Windows launcher (LocalStack + API + Workers + Web)
├── docker-compose.yml           # Orchestrates localstack, backend, image-worker, audio-worker
├── .env.example                 # Root environment template (copy to .env — gitignored)
├── app/                         # Flutter mobile app (.env.example -> .env is gitignored)
├── web_app/                     # React + Vite web app
├── backend/
│   ├── app/                     # FastAPI routes, auth, catalog, badges, privacy, pan-India seed
│   ├── assets/species/          # 25 real species photos + credits.csv (iNaturalist)
│   ├── services/
│   │   ├── aws/                 # config, boto3 clients, secrets/SSM, telemetry, events
│   │   ├── storage/             # LocalStorageBackend & S3StorageBackend
│   │   ├── database/            # SQLiteRepository & DynamoDBRepository (geohash)
│   │   └── inference/           # SQS helpers, image_worker, audio_worker, lambda_handler
│   └── tests/                   # Unit + LocalStack integration tests
├── ml/                          # BioCLIP 2 + BirdNET 3.0 pipelines, configs & reports
└── infrastructure/
    ├── cloudformation/          # Modular AWS IaC stacks
    ├── docker/                  # Dockerfiles for backend, image-worker & audio-worker
    └── localstack/init/         # 7 idempotent startup scripts (01–07)
```

---

## Getting Started

### Prerequisites
- **Docker Desktop** (for LocalStack + backend + ML workers)
- **Flutter 3.35+** (for mobile app)
- **Node.js 20+** (for React web app)
- **Python 3.11+** (optional, for running tests locally)

### 1. Configure Environment Files (never committed to Git)

```powershell
# Root config (set AWS_MODE=localstack and your LOCALSTACK_AUTH_TOKEN if using Pro)
Copy-Item .env.example .env

# Flutter app config (set your PC's LAN IP so your phone can reach port 8000)
Copy-Item app\.env.example app\.env
# Inside app/.env:
# API_BASE_URL=http://<YOUR-LAN-IP>:8000
```

### 2. One-Click Start (`start.bat`)

Double-click **`start.bat`** (or run `.\start.bat` in PowerShell). It starts:
1. `birdsight-localstack` (`http://localhost:4566`)
2. `birdsight-backend` (`http://localhost:8000` | Docs: `/docs`)
3. `birdsight-image-worker` (BioCLIP 2 + `image_head.joblib` loaded from S3)
4. `birdsight-audio-worker` (BirdNET 3.0 ONNX + `ffmpeg`)
5. React Web App (`http://localhost:5173`)

### 3. Run the Flutter Mobile App

```powershell
cd app
flutter pub get
flutter run --dart-define-from-file=.env
```

---

## Testing & Verification

```powershell
# Backend unit & mocked AWS tests
pytest backend/tests -v

# Live LocalStack integration test (while LocalStack is running)
$env:RUN_LOCALSTACK_TESTS="1"
$env:AWS_MODE="localstack"
$env:LOCALSTACK_ENDPOINT="http://localhost:4566"
pytest backend/tests/test_localstack_integration.py -v

# Flutter checks
cd app && flutter analyze && flutter test

# React production build
cd web_app && npm run build
```

---

## Privacy & Responsible Birdwatching

- We never publicly expose spotter names, emails, or user IDs on community sightings.
- Regular (non-sensitive) sightings retain their exact coordinates so birders can navigate directly via Google Maps.
- Critically endangered species (*Spoon-billed Sandpiper*, *Great Indian Bustard*, *Indian Vulture*) store `geohash_prefix = "PROTECTED"` in DynamoDB, suppress exact coordinates, and delay user-submitted entries by 24 hours.
- All 25 species thumbnails were fetched from **iNaturalist** with full source attribution recorded in `backend/assets/species/credits.csv`.

---

## Authors

- **Swapnil Naik**
- **Shashwat Upadhyay**

*Submitted for **Winter Hacks** — built with curiosity for India's winter wetlands and birds.*
