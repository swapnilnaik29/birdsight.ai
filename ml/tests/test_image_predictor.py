"""Mocked unit tests for ImagePredictor (no model downloads required)."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.config import load_config  # noqa: E402
from birdsight_ml.image import ImagePredictor  # noqa: E402
from birdsight_ml.schemas import load_species  # noqa: E402


class _FakeEmbedder:
    def embed_images(
        self,
        image_paths: list[Path],
        show_progress: bool = False,
        desc: str = "Embedding images",
    ) -> tuple[np.ndarray, list[Path]]:
        vec = np.zeros((len(image_paths), 8), dtype=np.float32)
        vec[:, 0] = 1.0
        return vec, [Path(p) for p in image_paths]


class _FakeClassifier:
    def __init__(self, probs: list[float]) -> None:
        self._probs = np.array([probs], dtype=np.float32)

    def predict_proba(self, embeddings: np.ndarray) -> np.ndarray:
        return self._probs


class TestImagePredictor(unittest.TestCase):
    def setUp(self) -> None:
        self.cfg = load_config()
        self.registry = load_species(self.cfg.species_path)
        self.classes = self.registry.codes
        self._tmpdir = tempfile.TemporaryDirectory()
        self.img_path = Path(self._tmpdir.name) / "bird.jpg"
        self.img_path.write_bytes(b"\xff\xd8\xff\xe0dummy-jpeg")

    def tearDown(self) -> None:
        self._tmpdir.cleanup()

    def test_returns_uncertain_below_threshold(self) -> None:
        self.cfg.image.min_confidence = 0.95
        self.cfg.image.possible_confidence = 0.60

        # 0.75 -> possible_match
        probs_mid = [0.01] * len(self.classes)
        probs_mid[0] = 0.75
        pred_mid = ImagePredictor(
            config=self.cfg,
            registry=self.registry,
            embedder=_FakeEmbedder(),  # type: ignore[arg-type]
            artifact={"classes": self.classes, "model": _FakeClassifier(probs_mid)},
        )
        res_mid = pred_mid.predict(self.img_path)
        self.assertEqual(res_mid.status, "uncertain")
        self.assertEqual(res_mid.confidence_tier, "possible_match")

        # 0.40 -> not_sure
        probs_low = [0.02] * len(self.classes)
        probs_low[0] = 0.40
        predictor = ImagePredictor(
            config=self.cfg,
            registry=self.registry,
            embedder=_FakeEmbedder(),  # type: ignore[arg-type]
            artifact={"classes": self.classes, "model": _FakeClassifier(probs_low)},
        )
        result = predictor.predict(self.img_path)

        self.assertEqual(result.status, "uncertain")
        self.assertEqual(result.confidence_tier, "not_sure")
        self.assertEqual(result.message, "Not sure, try another angle")
        self.assertFalse(result.verified)
        self.assertEqual(result.model_name, "bioclip-2 + logreg")
        self.assertIsNotNone(result.top1)
        self.assertAlmostEqual(result.confidence, 0.40, places=5)

    def test_top3_sorted_descending(self) -> None:
        self.cfg.image.min_confidence = 0.50
        self.cfg.image.possible_confidence = 0.30
        probs = [0.0] * len(self.classes)
        probs[2] = 0.15
        probs[5] = 0.65
        probs[9] = 0.20  # spoon_biled_sandpiper (sensitive: true)

        predictor = ImagePredictor(
            config=self.cfg,
            registry=self.registry,
            embedder=_FakeEmbedder(),  # type: ignore[arg-type]
            artifact={"classes": self.classes, "model": _FakeClassifier(probs)},
        )
        result = predictor.predict(self.img_path)

        self.assertEqual(result.status, "confident")
        self.assertIsNone(result.message)
        self.assertEqual(len(result.top3), 3)
        confidences = [pred.confidence for pred in result.top3]
        self.assertEqual(confidences, sorted(confidences, reverse=True))
        self.assertEqual(
            [pred.species_code for pred in result.top3],
            [self.classes[5], self.classes[9], self.classes[2]],
        )
        self.assertEqual(result.top1, result.top3[0])
        self.assertTrue(result.sensitive)

    def test_trained_head_validation_mean_max_prob_above_half(self) -> None:
        model_path = self.cfg.model_head_path
        val_cache = self.cfg.embeddings_dir / "validation.npz"
        if not model_path.is_file() or not val_cache.is_file():
            self.skipTest("Trained image_head.joblib or validation.npz cache not present.")

        import joblib

        artifact = joblib.load(model_path)
        with np.load(val_cache, allow_pickle=False) as cached:
            x_val = cached["X"].astype(np.float32)

        probs = artifact["model"].predict_proba(x_val)
        mean_max_prob = float(np.mean(np.max(probs, axis=1)))
        self.assertGreater(mean_max_prob, 0.5)


if __name__ == "__main__":
    unittest.main()
