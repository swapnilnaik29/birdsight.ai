import { useEffect, useState } from 'react';
import { CheckCircle2, LocateFixed, X } from 'lucide-react';
import type { PredictionCandidate } from '../types';
import type { createApi } from '../api';

interface Props {
  candidate: PredictionCandidate;
  source: 'image_ai' | 'audio_ai';
  api: ReturnType<typeof createApi>;
  onClose: () => void;
  onShared: (message: string) => void;
}

export function ShareSightingModal({ candidate, source, api, onClose, onShared }: Props) {
  const [coords, setCoords] = useState<{ lat: number; lon: number } | null>(null);
  const [locating, setLocating] = useState(false);
  const [locationLabel, setLocationLabel] = useState('');
  const [habitatTag, setHabitatTag] = useState('Wetland');
  const [confirmStep, setConfirmStep] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const attachLocation = () => {
    if (!navigator.geolocation) {
      setError('Location is not supported in this browser.');
      return;
    }
    setLocating(true);
    setError(null);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setCoords({ lat: pos.coords.latitude, lon: pos.coords.longitude });
        setLocating(false);
      },
      () => {
        setError('Approximate GPS location is required to share a sighting.');
        setLocating(false);
      },
      { timeout: 10000 },
    );
  };

  useEffect(() => {
    attachLocation();
  }, []);

  const handleSubmit = async () => {
    if (!coords) return;
    setSubmitting(true);
    setError(null);
    try {
      const res = await api.submitSighting({
        species_code: candidate.species_code!,
        source,
        confidence: candidate.confidence,
        latitude: coords.lat,
        longitude: coords.lon,
        location_label: locationLabel.trim(),
        habitat_tag: habitatTag.trim(),
      });
      const badge = res.newly_awarded_badges?.[0]?.title;
      onShared(
        badge
          ? `Sighting shared anonymously! Badge unlocked: ${badge}`
          : 'Sighting shared anonymously.',
      );
      onClose();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-card" onClick={(e) => e.stopPropagation()}>
        <div className="section-head">
          <div>
            <h3>{confirmStep ? 'Confirm sighting' : 'Share community sighting'}</h3>
            <p className="small">
              {candidate.common_name} • {source === 'image_ai' ? 'Identified by photo' : 'Identified by call'}
            </p>
          </div>
          <button className="btn btn-ghost" onClick={onClose} aria-label="Close">
            <X size={18} />
          </button>
        </div>

        {error && <div className="error-box" style={{ marginBottom: 12 }}>{error}</div>}

        {!confirmStep ? (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
            <button
              className="btn btn-secondary"
              style={{ background: coords ? 'var(--frost)' : 'var(--buttercream-bg)' }}
              onClick={attachLocation}
              disabled={locating}
            >
              {coords ? <CheckCircle2 size={17} /> : <LocateFixed size={17} />}
              {locating
                ? 'Getting approximate GPS...'
                : coords
                  ? 'Approximate GPS attached (required)'
                  : 'Attach approximate GPS (required)'}
            </button>

            <label className="small">
              General area name (optional)
              <input
                className="input"
                style={{ marginTop: 4 }}
                placeholder="e.g. Pashan Lake, Pune"
                value={locationLabel}
                onChange={(e) => setLocationLabel(e.target.value)}
              />
            </label>

            <label className="small">
              Habitat tag (optional)
              <input
                className="input"
                style={{ marginTop: 4 }}
                placeholder="Wetland, Lake, Grassland..."
                value={habitatTag}
                onChange={(e) => setHabitatTag(e.target.value)}
              />
            </label>

            <button
              className="btn btn-primary"
              disabled={!coords}
              onClick={() => setConfirmStep(true)}
            >
              Review & Preview
            </button>
          </div>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
            <div
              className="card"
              style={{
                background: candidate.sensitive ? 'var(--soft-coral-bg)' : 'var(--frost-light)',
                boxShadow: 'none',
              }}
            >
              <p className="small" style={{ color: 'var(--deep-fjord)' }}>
                {candidate.sensitive
                  ? 'Sensitive species: exact coordinates are suppressed and public visibility is delayed by 24 hours to protect wildlife.'
                  : 'Your identity stays anonymous. Your GPS location is shown on the Explore map so others can navigate there.'}
              </p>
            </div>
            <div style={{ display: 'flex', gap: 10 }}>
              <button className="btn btn-secondary" style={{ flex: 1 }} onClick={() => setConfirmStep(false)}>
                Back
              </button>
              <button className="btn btn-primary" style={{ flex: 1 }} disabled={submitting} onClick={handleSubmit}>
                {submitting ? 'Sharing...' : 'Share anonymously'}
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
