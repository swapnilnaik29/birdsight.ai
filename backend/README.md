# birdsight.ai — FastAPI Backend

Local LAN backend for **birdsight.ai**. Serves authentication (SQLite + scrypt + JWT), the exact 25-species catalogue loaded directly from `ml/configs/species.yaml`, user-scoped **Birddex** collection & badges, privacy-safe community sightings, and an integration boundary over the existing `ml/` (`birdsight_ml`) image and audio pipelines.

## Setup

```bash
cd backend
python -m venv .venv
# Windows PowerShell:
.venv\Scripts\Activate.ps1
# macOS / Linux:
# source .venv/bin/activate

pip install -r requirements.txt
cp .env.example .env
```

Optional ML runtime packages (`open_clip_torch`, `birdnet>=0.2.0`, `soundfile`) are documented in `../ml/requirements.txt`.

## Run Locally on LAN

Run from the repository root (or inside `backend/`):

```bash
uvicorn app.main:app --host 0.0.0.0 --port 8000 --app-dir backend
```

Interactive API docs: `http://<LAN-IP>:8000/docs`
Health & ML readiness: `http://<LAN-IP>:8000/health`

## Tests

```bash
pytest backend/tests -v
```
