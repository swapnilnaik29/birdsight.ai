"""BirdNET 3.0 audio classifier supporting open-set and optional Geo 3.0 filtering."""

from __future__ import annotations

import logging
import math
import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Any

import yaml

from birdsight_ml.config import MLConfig, load_config
from birdsight_ml.schemas import (
    IdentifyResult,
    PredictionStatus,
    SpeciesPrediction,
    SpeciesRegistry,
    classify_confidence_tier,
    load_species,
    validate_media_file,
)

logger = logging.getLogger(__name__)


def load_audio_species_map(map_path: Path) -> dict[str, str]:
    """Load ``BirdNET label -> species_code`` mapping from ``audio_species_map.yaml``."""
    if not map_path.is_file():
        raise FileNotFoundError(
            f"Audio species map not found at {map_path}. Run scripts/build_audio_map.py first."
        )
    with map_path.open("r", encoding="utf-8") as handle:
        raw: dict[str, str | None] = yaml.safe_load(handle) or {}
    return {
        label: code
        for code, label in raw.items()
        if isinstance(label, str) and label.strip()
    }


def _probe_duration_s(audio_path: Path) -> float | None:
    """Return audio duration in seconds via soundfile, or ``None`` if unreadable."""
    try:
        import soundfile as sf

        return float(sf.info(str(audio_path)).duration)
    except Exception:
        return None


def _convert_to_wav(source: Path, dest_wav: Path) -> Path:
    """Convert non-native audio formats (m4a/aac/webm/3gp) to mono WAV via ffmpeg."""
    ffmpeg_bin = shutil.which("ffmpeg")
    if ffmpeg_bin is None:
        raise RuntimeError(
            "ffmpeg is required to decode .m4a/.aac/.webm/.3gp audio files, but it was not "
            "found on PATH. Install ffmpeg (e.g. `winget install Gyan.FFmpeg` on Windows, "
            "`sudo apt install ffmpeg` on Debian/Ubuntu, or `brew install ffmpeg` on macOS)."
        )

    proc = subprocess.run(
        [ffmpeg_bin, "-y", "-i", str(source), "-ac", "1", "-vn", str(dest_wav)],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0 or not dest_wav.is_file():
        stderr_tail = (proc.stderr or "").strip().splitlines()[-3:]
        raise RuntimeError(
            f"ffmpeg failed to convert '{source.name}' (exit {proc.returncode}): "
            + " | ".join(stderr_tail)
        )
    return dest_wav


def _parse_birdnet_label(label: str) -> tuple[str, str]:
    """Split BirdNET ``'Scientific Name_Common Name'`` into ``(scientific, common)``."""
    cleaned = label.strip()
    if "_" in cleaned:
        sci, common = cleaned.split("_", 1)
        return sci.strip() or cleaned, common.strip() or cleaned
    return cleaned, cleaned


class AudioPredictor:
    """Lazy-loading BirdNET 3.0 ONNX predictor with open-set and Geo 3.0 support."""

    def __init__(
        self,
        config: MLConfig | None = None,
        registry: SpeciesRegistry | None = None,
        label_to_code: dict[str, str] | None = None,
        model: Any | None = None,
        geo_model: Any | None = None,
    ) -> None:
        self.config = config or load_config()
        self.registry = registry or load_species(self.config.species_path)
        self._label_to_code = label_to_code
        self._model = model
        self._geo_model = geo_model

    def _ensure_loaded(self) -> tuple[Any, dict[str, str]]:
        if self._label_to_code is None:
            self._label_to_code = load_audio_species_map(self.config.audio_map_path)
        if self._model is None:
            import birdnet

            logger.info("Loading BirdNET 3.0 acoustic ONNX model")
            self._model = birdnet.load("acoustic", "3.0", "onnx")
        return self._model, self._label_to_code

    def _get_geo_species(
        self,
        lat: float | None,
        lon: float | None,
        week: int | None,
    ) -> set[str] | None:
        """Load BirdNET Geo 3.0 and return plausible BirdNET labels, or ``None``."""
        audio_cfg = self.config.audio
        if not audio_cfg.use_geo_filter:
            return None

        resolved_lat = lat if lat is not None else audio_cfg.default_lat
        resolved_lon = lon if lon is not None else audio_cfg.default_lon
        resolved_week = week if week is not None else audio_cfg.default_week

        if resolved_lat is None or resolved_lon is None:
            logger.warning(
                "audio.use_geo_filter=True but lat/lon are not set; skipping geo filter."
            )
            return None

        if self._geo_model is None:
            import birdnet

            logger.info("Loading BirdNET 3.0 geo ONNX model")
            self._geo_model = birdnet.load("geo", "3.0", "onnx")

        geo_result = self._geo_model.predict(
            float(resolved_lat),
            float(resolved_lon),
            week=resolved_week,
            min_confidence=audio_cfg.geo_min_confidence,
        )
        plausible: set[str] = set(geo_result.to_set())
        logger.info(
            "Applied BirdNET Geo 3.0 filter (lat=%.4f, lon=%.4f, week=%s): %d plausible species",
            resolved_lat,
            resolved_lon,
            resolved_week,
            len(plausible),
        )
        return plausible

    def _aggregate_windows(
        self,
        raw_result: Any,
        label_to_code: dict[str, str],
        open_set: bool,
        geo_species: set[str] | None,
    ) -> tuple[dict[str, float], int, dict[str, tuple[float, float]]]:
        """Aggregate BirdNET windows by max confidence per species label.

        Treats NaN/non-finite confidences (e.g. digital silence) as 0.0.
        Returns ``(max_scores_by_label, n_windows_detected, best_windows_by_label)``.
        """
        max_scores: dict[str, float] = {}
        best_windows: dict[str, tuple[float, float]] = {}
        detected_windows: set[tuple[float, float]] = set()

        if raw_result is None or not hasattr(raw_result, "to_dataframe"):
            return max_scores, 0, best_windows

        df = raw_result.to_dataframe()
        if df is None or len(df) == 0:
            return max_scores, 0, best_windows

        if not {"species_name", "confidence"}.issubset(df.columns):
            logger.warning("Unexpected BirdNET DataFrame columns %s.", list(df.columns))
            return max_scores, 0, best_windows

        has_times = {"start_time", "end_time"}.issubset(df.columns)
        saw_nan = False

        for _, row in df.iterrows():
            raw_conf = float(row["confidence"])
            if not math.isfinite(raw_conf):
                saw_nan = True
                conf = 0.0
            else:
                conf = max(0.0, min(1.0, raw_conf))

            if conf <= 0.0:
                continue

            label = str(row["species_name"])
            if not open_set and label not in label_to_code:
                continue
            if geo_species is not None and label not in geo_species:
                continue

            win_start = float(row["start_time"]) if has_times else 0.0
            win_end = float(row["end_time"]) if has_times else 0.0
            detected_windows.add((round(win_start, 3), round(win_end, 3)))

            if conf > max_scores.get(label, 0.0):
                max_scores[label] = conf
                best_windows[label] = (round(win_start, 3), round(win_end, 3))

        if saw_nan:
            logger.warning("BirdNET emitted NaN/non-finite scores (digital silence); treated as 0.")

        return max_scores, len(detected_windows), best_windows

    def _to_prediction(
        self,
        label: str,
        confidence: float,
        label_to_code: dict[str, str],
    ) -> SpeciesPrediction:
        code = label_to_code.get(label)
        if code is not None:
            info = self.registry.get_by_code(code)
            if info is not None:
                return SpeciesPrediction(
                    species_code=info.species_code,
                    common_name=info.common_name,
                    scientific_name=info.scientific_name,
                    confidence=round(confidence, 6),
                    sensitive=info.sensitive,
                    in_collection=True,
                )

        sci, common = _parse_birdnet_label(label)
        return SpeciesPrediction(
            species_code=None,
            common_name=common,
            scientific_name=sci,
            confidence=round(confidence, 6),
            sensitive=False,
            in_collection=False,
        )

    def predict(
        self,
        path: str | Path,
        lat: float | None = None,
        lon: float | None = None,
        week: int | None = None,
    ) -> IdentifyResult:
        """Identify bird vocalizations from an audio file using BirdNET 3.0 ONNX."""
        audio_cfg = self.config.audio
        all_exts = list(audio_cfg.direct_extensions) + list(audio_cfg.ffmpeg_extensions)
        validated = validate_media_file(
            path,
            allowed_extensions=all_exts,
            max_size_mb=audio_cfg.max_audio_size_mb,
            kind="audio",
        )

        start = time.perf_counter()
        model, label_to_code = self._ensure_loaded()
        geo_species = self._get_geo_species(lat=lat, lon=lon, week=week)

        custom_species: list[str] | None
        if audio_cfg.open_set:
            custom_species = sorted(geo_species) if geo_species is not None else None
        else:
            mapped = list(label_to_code.keys())
            custom_species = (
                [lbl for lbl in mapped if lbl in geo_species]
                if geo_species is not None
                else mapped
            )

        with tempfile.TemporaryDirectory() as tmpdir:
            if validated.suffix.lower() in {e.lower() for e in audio_cfg.ffmpeg_extensions}:
                working_path = _convert_to_wav(validated, Path(tmpdir) / "converted.wav")
            else:
                working_path = validated

            duration_s = _probe_duration_s(working_path)
            if duration_s is not None and duration_s > audio_cfg.max_duration_s:
                raise ValueError(
                    f"Audio duration {duration_s:.1f}s exceeds max_duration_s="
                    f"{audio_cfg.max_duration_s:.1f}s"
                )

            if (custom_species is not None and len(custom_species) == 0) or (
                duration_s is not None and duration_s <= 0.0
            ):
                scores_by_label: dict[str, float] = {}
                n_windows = 0
                best_windows: dict[str, tuple[float, float]] = {}
            else:
                try:
                    raw_result = model.predict(
                        str(working_path),
                        custom_species_list=custom_species,
                        top_k=None,
                        default_confidence_threshold=0.0,
                        show_stats=None,
                    )
                    if hasattr(raw_result, "input_durations") and len(raw_result.input_durations) > 0:
                        actual_dur = float(raw_result.input_durations[0])
                        if actual_dur > audio_cfg.max_duration_s:
                            raise ValueError(
                                f"Audio duration {actual_dur:.1f}s exceeds max_duration_s="
                                f"{audio_cfg.max_duration_s:.1f}s"
                            )
                    if (
                        hasattr(raw_result, "unprocessable_inputs")
                        and len(raw_result.unprocessable_inputs) > 0
                    ):
                        logger.warning(
                            "BirdNET could not process audio '%s' (short/corrupt).", validated
                        )
                        scores_by_label = {}
                        n_windows = 0
                        best_windows = {}
                    else:
                        scores_by_label, n_windows, best_windows = self._aggregate_windows(
                            raw_result=raw_result,
                            label_to_code=label_to_code,
                            open_set=audio_cfg.open_set,
                            geo_species=geo_species,
                        )
                except ValueError as exc:
                    logger.warning("BirdNET returned no usable windows for %s: %s", validated, exc)
                    scores_by_label = {}
                    n_windows = 0
                    best_windows = {}

        latency_ms = (time.perf_counter() - start) * 1000.0
        ranked = sorted(scores_by_label.items(), key=lambda item: (-item[1], item[0]))

        if not ranked:
            return IdentifyResult(
                source="audio",
                top1=None,
                top3=[],
                confidence=0.0,
                status="no_detection",
                confidence_tier="not_sure",
                verified=False,
                sensitive=False,
                model_name=audio_cfg.model_name,
                latency_ms=round(max(0.0, latency_ms), 3),
                message="No bird vocalization detected in the audio clip.",
                details={
                    "n_windows_detected": 0,
                    "best_window": None,
                    "open_set": audio_cfg.open_set,
                    "geo_filtered": geo_species is not None,
                },
            )

        top3 = [
            self._to_prediction(label, conf, label_to_code) for label, conf in ranked[:3]
        ]
        top1 = top3[0]
        top1_label = ranked[0][0]

        status: PredictionStatus
        message: str | None
        tier = classify_confidence_tier(
            top1.confidence,
            audio_cfg.min_confidence,
            audio_cfg.possible_confidence,
        )
        if tier == "confident":
            status = "confident"
            message = None
        elif tier == "possible_match":
            status = "uncertain"
            message = "Possible match; try recording closer with less noise."
        else:
            status = "uncertain"
            message = "Not sure; audio signal is weak or noisy."

        best_win = list(best_windows[top1_label]) if top1_label in best_windows else None
        return IdentifyResult(
            source="audio",
            top1=top1,
            top3=top3,
            confidence=top1.confidence,
            status=status,
            confidence_tier=tier,
            verified=False,
            sensitive=any(pred.sensitive for pred in top3),
            model_name=audio_cfg.model_name,
            latency_ms=round(max(0.0, latency_ms), 3),
            message=message,
            details={
                "n_windows_detected": n_windows,
                "best_window": best_win,
                "open_set": audio_cfg.open_set,
                "geo_filtered": geo_species is not None,
            },
        )
