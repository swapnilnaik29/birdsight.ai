# BirdSight AI — ML Module (`birdsight_ml`)

## Overview

`birdsight_ml` provides bird species identification across two independent modalities:

1. **Image (`birdsight_ml.image`):** Extracts frozen L2-normalized embeddings from **BioCLIP 2** (`hf-hub:imageomics/bioclip-2` via `open_clip`) and classifies the 25 target species in `ml/configs/species.yaml` with a scikit-learn `LogisticRegression` head (`ml/models/image_head.joblib`), benchmarked against a zero-shot BioCLIP 2 baseline (`"a photo of {scientific_name}"`).
2. **Audio (`birdsight_ml.audio`):** Runs pretrained **BirdNET 3.0** (`birdnet.load("acoustic", "3.0", "onnx")`) in **open-set mode** (`audio.open_set: true`) over all ~12K BirdNET species, flagging predictions that match `ml/configs/species.yaml` (`in_collection: true`, `species_code` set) vs. out-of-collection species (`in_collection: false`, `species_code: null`), with optional BirdNET Geo 3.0 filtering (`audio.use_geo_filter`) and silence/`NaN` guards.

---

## Setup

Python **3.11+** (`.venv` at the repository root) is supported.

Before installing dependencies, upgrade `pip`:

```bash
python -m pip install --upgrade pip
pip install -r ml/requirements.txt
pip install "birdnet>=0.2.0"
```

For `.m4a`, `.aac`, `.webm`, or `.3gp` audio files, `ffmpeg` must also be installed and on `PATH` (e.g. `winget install Gyan.FFmpeg` on Windows, `sudo apt install ffmpeg` on Linux, or `brew install ffmpeg` on macOS). `.wav`, `.mp3`, `.ogg`, and `.flac` load directly without `ffmpeg`.

Configuration lives in `ml/configs/config.yaml` (`batch_size`, `seed`, `max_train_per_class`, `image.min_confidence`, and paths) and `ml/configs/species.yaml`.

---

## Train, Evaluate, and Predict

Images are read from `ml/data/processed/birds525/{train,validation,test}/<species_code>/*.jpg` (falling back to `ml/data/processed/{train,validation,test}` if `birds525/` is absent), plus optional `ml/data/external_test/<species_code>/*.jpg`.

### 1. Extract Embeddings & Train Head
Extracts/caches BioCLIP 2 embeddings (`train`, `validation`, `test`) to `ml/data/processed/embeddings/{split}.npz`, selects `C` by lowest validation log-loss, fits on train only, and saves `ml/models/image_head.joblib`:

```bash
python ml/scripts/train_image.py
```

### 2. Build Unknown Set & Evaluate Open-Set Threshold
Export 40 random unseen Birds-525 species (`validation` and `test`, 5 images/class) to `ml/data/unknown/` for open-set calibration, then run evaluation:

```bash
python ml/scripts/make_unknown_set.py
python ml/scripts/evaluate_image.py
```

This evaluates zero-shot and trained head on `validation` and `test` (and `external_test` if present), sweeps thresholds `0.05..0.95` on `validation` to maximize unknown rejection rate subject to `known_coverage >= 0.90`, updates `image.min_confidence` in `ml/configs/config.yaml`, and writes `ml/reports/{metrics.json,per_class.csv,threshold_sweep.csv,threshold_sweep_open_set.csv,confusion_matrix.png,open_set_threshold_curve.png}`.

### 3. Audio Setup & Evaluation (BirdNET 3.0)
Generate `ml/configs/audio_species_map.yaml` matching `species.yaml` scientific names against BirdNET 3.0 labels, then optionally evaluate on a labeled folder (`<species_code>/*.wav|mp3|ogg|flac`):

```bash
python ml/scripts/build_audio_map.py
python ml/scripts/evaluate_audio.py --dir ml/data/audio_test
```

### 4. Predict Demo & Unit Tests

```bash
# Single image or audio prediction (prints IdentifyResult JSON)
python ml/scripts/predict_demo.py --image path/to/bird.jpg
python ml/scripts/predict_demo.py --audio path/to/call.wav

# Mocked unit tests (no model downloads)
python -m unittest discover -s ml/tests -v
```

From Python (models load lazily once per process):

```python
from birdsight_ml.service import identify_audio, identify_image

img_result = identify_image("path/to/bird.jpg")
aud_result = identify_audio("path/to/call.wav")
```

---

## Results

### Closed-Set Classification (`C = 100.0`, 60 train images/class)

| Split | Model | Samples | Top-1 | Top-3 | Macro-F1 |
|---|---|---:|---:|---:|---:|
| validation | zero_shot | 125 | 0.9920 | 0.9920 | 0.9919 |
| validation | trained_head | 125 | 0.9920 | 0.9920 | 0.9919 |
| test | zero_shot | 125 | 0.9840 | 1.0000 | 0.9838 |
| test | trained_head | 125 | 1.0000 | 1.0000 | 1.0000 |

### Open-Set Threshold Selection (25 Known vs 40 Unknown Species)

Chosen `image.min_confidence`: **`0.95`** (selected on validation maximizing `unknown_rejection_rate` with `known_coverage >= 0.90`).

| Split | Known Samples | Unknown Samples | Known Coverage | Known Accepted Acc | Unknown Rejection Rate |
|---|---:|---:|---:|---:|---:|
| validation | 125 | 200 | 1.0000 | 0.9920 | 1.0000 |
| test | 125 | 200 | 0.9760 | 1.0000 | 0.9950 |

---

## Result Format (`IdentifyResult`)

- `source`: `"image" | "audio"`
- `top1`: `SpeciesPrediction | None` (`species_code` or `null` when `in_collection: false`, `common_name`, `scientific_name`, `confidence`, `sensitive`, `in_collection`)
- `top3`: `list[SpeciesPrediction]` (sorted descending by confidence)
- `confidence`: `float` (`0.0–1.0`)
- `status`: `"confident" | "uncertain" | "no_detection"`
- `verified`: `bool = False`
- `sensitive`: `bool` (`True` if any returned species has `sensitive: true`)
- `model_name`: `str` (`"bioclip-2 + logreg"` for image head)
- `latency_ms`: `float`
- `message`: `str | None` (`"Not sure, try another angle"` when below threshold)

---

## Licenses & Limitations

- **BioCLIP 2 (`imageomics/bioclip-2`):** MIT License — <https://huggingface.co/imageomics/bioclip-2>.
- **BirdNET 3.0:** Code is MIT. **License warning:** BirdNET 2.4 models were licensed under **CC BY-NC-SA 4.0** (non-commercial); verify the exact **BirdNET 3.0** model weight license terms on the official release page (<https://github.com/birdnet-team/birdnet/releases>) before commercial deployment.
- **Limitations:**
  - Open-set audio can identify species outside the 25-species list (`in_collection: false`, `species_code: null`), whereas the image head is a closed 25-species classifier (unknown birds are handled by a confidence threshold, which is imperfect for visually similar species).
  - BirdNET confidence scores are **not calibrated probabilities**; thresholds should be tuned empirically on target audio (`evaluate_audio.py`).
  - Two species in `species.yaml` (`lesser_adjutant`, `indian_bustard`) are **image-only** because they are absent from the BirdNET 3.0 label list (`null` in `ml/configs/audio_species_map.yaml`).
  - Birds-525 studio/curated crops may differ from real-world mobile photos (`external_test` measures that domain gap).
