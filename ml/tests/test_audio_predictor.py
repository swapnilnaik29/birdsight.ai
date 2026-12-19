"""Mocked unit tests for AudioPredictor (open-set, closed-set, and Geo 3.0 filter)."""

from __future__ import annotations

import math
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Any

import pandas as pd

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.audio import AudioPredictor  # noqa: E402
from birdsight_ml.config import load_config  # noqa: E402
from birdsight_ml.schemas import load_species  # noqa: E402


class _FakeBirdNETResult:
    def __init__(self, rows: list[dict[str, Any]]) -> None:
        self._df = pd.DataFrame(rows)
        self.input_durations = [6.0]
        self.unprocessable_inputs: list[str] = []

    def to_dataframe(self) -> pd.DataFrame:
        return self._df


class _FakeBirdNETModel:
    def __init__(self, rows: list[dict[str, Any]]) -> None:
        self._rows = rows

    def predict(self, *args: Any, **kwargs: Any) -> _FakeBirdNETResult:
        return _FakeBirdNETResult(self._rows)


class _FakeGeoResult:
    def __init__(self, species: set[str]) -> None:
        self._species = species

    def to_set(self) -> set[str]:
        return set(self._species)


class _FakeGeoModel:
    def __init__(self, species: set[str]) -> None:
        self._species = species

    def predict(self, *args: Any, **kwargs: Any) -> _FakeGeoResult:
        return _FakeGeoResult(self._species)


class TestAudioPredictor(unittest.TestCase):
    def setUp(self) -> None:
        self.cfg = load_config()
        self.registry = load_species(self.cfg.species_path)
        self.label_to_code = {
            "Grus virgo_Demoiselle Crane": "demoiselle_crane",
            "Anas platyrhynchos_Mallard": "mallard_duck",
            "Calidris pygmaea_Spoon-billed Sandpiper": "spoon_biled_sandpiper",
            "Upupa epops_Common Hoopoe": "hoopoes",
        }
        self._tmpdir = tempfile.TemporaryDirectory()
        self.audio_path = Path(self._tmpdir.name) / "clip.wav"
        self.audio_path.write_bytes(b"RIFF\x24\x00\x00\x00WAVEfmt ")

    def tearDown(self) -> None:
        self._tmpdir.cleanup()

    def test_open_set_identifies_out_of_collection_species(self) -> None:
        self.cfg.audio.open_set = True
        self.cfg.audio.min_confidence = 0.50
        fake_rows = [
            {
                "start_time": 0.0,
                "end_time": 3.0,
                "species_name": "Eudynamys scolopaceus_Asian Koel",
                "confidence": 0.88,
            },
            {
                "start_time": 3.0,
                "end_time": 6.0,
                "species_name": "Upupa epops_Common Hoopoe",
                "confidence": 0.42,
            },
        ]
        predictor = AudioPredictor(
            config=self.cfg,
            registry=self.registry,
            label_to_code=self.label_to_code,
            model=_FakeBirdNETModel(fake_rows),
        )
        result = predictor.predict(self.audio_path)

        self.assertEqual(result.status, "confident")
        self.assertIsNotNone(result.top1)
        assert result.top1 is not None
        self.assertIsNone(result.top1.species_code)
        self.assertFalse(result.top1.in_collection)
        self.assertEqual(result.top1.common_name, "Asian Koel")
        self.assertEqual(result.top1.scientific_name, "Eudynamys scolopaceus")
        self.assertTrue(result.top3[1].in_collection)
        self.assertEqual(result.top3[1].species_code, "hoopoes")

    def test_closed_set_returns_no_detection_when_nothing_mapped_or_nan(self) -> None:
        self.cfg.audio.open_set = False
        fake_rows = [
            {
                "start_time": 0.0,
                "end_time": 3.0,
                "species_name": "Passer domesticus_House Sparrow",
                "confidence": 0.95,
            },
            {
                "start_time": 3.0,
                "end_time": 6.0,
                "species_name": "Grus virgo_Demoiselle Crane",
                "confidence": math.nan,
            },
        ]
        predictor = AudioPredictor(
            config=self.cfg,
            registry=self.registry,
            label_to_code=self.label_to_code,
            model=_FakeBirdNETModel(fake_rows),
        )
        result = predictor.predict(self.audio_path)

        self.assertEqual(result.source, "audio")
        self.assertEqual(result.status, "no_detection")
        self.assertIsNone(result.top1)
        self.assertEqual(result.top3, [])
        self.assertEqual(result.confidence, 0.0)
        self.assertFalse(result.verified)
        self.assertEqual(result.model_name, "birdnet-3.0-onnx")

    def test_top3_sorted_descending_and_sensitive_flagged(self) -> None:
        self.cfg.audio.open_set = True
        self.cfg.audio.min_confidence = 0.50
        fake_rows = [
            {
                "start_time": 0.0,
                "end_time": 3.0,
                "species_name": "Anas platyrhynchos_Mallard",
                "confidence": 0.40,
            },
            {
                "start_time": 3.0,
                "end_time": 6.0,
                "species_name": "Calidris pygmaea_Spoon-billed Sandpiper",
                "confidence": 0.85,
            },
            {
                "start_time": 0.0,
                "end_time": 3.0,
                "species_name": "Upupa epops_Common Hoopoe",
                "confidence": 0.60,
            },
            {
                "start_time": 3.0,
                "end_time": 6.0,
                "species_name": "Grus virgo_Demoiselle Crane",
                "confidence": 0.25,
            },
        ]
        predictor = AudioPredictor(
            config=self.cfg,
            registry=self.registry,
            label_to_code=self.label_to_code,
            model=_FakeBirdNETModel(fake_rows),
        )
        result = predictor.predict(self.audio_path)

        self.assertEqual(result.status, "confident")
        self.assertFalse(result.verified)
        self.assertTrue(result.sensitive)
        self.assertEqual(len(result.top3), 3)
        confidences = [pred.confidence for pred in result.top3]
        self.assertEqual(confidences, sorted(confidences, reverse=True))
        self.assertEqual(
            [pred.species_code for pred in result.top3],
            ["spoon_biled_sandpiper", "hoopoes", "mallard_duck"],
        )
        self.assertEqual(result.details["best_window"], [3.0, 6.0])

    def test_geo_filter_restricts_predictions(self) -> None:
        self.cfg.audio.open_set = True
        self.cfg.audio.use_geo_filter = True
        fake_rows = [
            {
                "start_time": 0.0,
                "end_time": 3.0,
                "species_name": "Eudynamys scolopaceus_Asian Koel",
                "confidence": 0.90,
            },
            {
                "start_time": 0.0,
                "end_time": 3.0,
                "species_name": "Upupa epops_Common Hoopoe",
                "confidence": 0.70,
            },
        ]
        predictor = AudioPredictor(
            config=self.cfg,
            registry=self.registry,
            label_to_code=self.label_to_code,
            model=_FakeBirdNETModel(fake_rows),
            geo_model=_FakeGeoModel({"Upupa epops_Common Hoopoe"}),
        )
        result = predictor.predict(self.audio_path)

        self.assertEqual(result.status, "confident")
        self.assertEqual(result.confidence_tier, "confident")
        assert result.top1 is not None
        self.assertEqual(result.top1.species_code, "hoopoes")
        self.assertTrue(result.details["geo_filtered"])

    def test_audio_confidence_tiers(self) -> None:
        self.cfg.audio.open_set = True
        self.cfg.audio.min_confidence = 0.50
        self.cfg.audio.possible_confidence = 0.20

        # 0.35 -> possible_match
        res_possible = AudioPredictor(
            config=self.cfg,
            registry=self.registry,
            label_to_code=self.label_to_code,
            model=_FakeBirdNETModel(
                [
                    {
                        "start_time": 0.0,
                        "end_time": 3.0,
                        "species_name": "Upupa epops_Common Hoopoe",
                        "confidence": 0.35,
                    }
                ]
            ),
        ).predict(self.audio_path)
        self.assertEqual(res_possible.status, "uncertain")
        self.assertEqual(res_possible.confidence_tier, "possible_match")

        # 0.10 -> not_sure
        res_low = AudioPredictor(
            config=self.cfg,
            registry=self.registry,
            label_to_code=self.label_to_code,
            model=_FakeBirdNETModel(
                [
                    {
                        "start_time": 0.0,
                        "end_time": 3.0,
                        "species_name": "Upupa epops_Common Hoopoe",
                        "confidence": 0.10,
                    }
                ]
            ),
        ).predict(self.audio_path)
        self.assertEqual(res_low.status, "uncertain")
        self.assertEqual(res_low.confidence_tier, "not_sure")


if __name__ == "__main__":
    unittest.main()
