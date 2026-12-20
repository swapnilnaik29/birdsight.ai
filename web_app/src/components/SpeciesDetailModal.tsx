import {
  AudioLines,
  BookOpen,
  Camera,
  CheckCircle2,
  Compass,
  Globe2,
  PlaneTakeoff,
  Shield,
  Trees,
  X,
} from 'lucide-react';
import type { SpeciesEntry } from '../types';
import { resolveImg } from '../api';

interface Props {
  species: SpeciesEntry;
  baseUrl: string;
  onClose: () => void;
  onGoIdentify: () => void;
  onGoHear: () => void;
}

export function SpeciesDetailModal({ species, baseUrl, onClose, onGoIdentify, onGoHear }: Props) {
  const img = resolveImg(baseUrl, species.image_url);
  const num = `#${String(species.model_index + 1).padStart(2, '0')}`;

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-card" onClick={(e) => e.stopPropagation()}>
        <div className="section-head">
          <span className="pill pill-teal">
            <BookOpen size={13} /> {num} • Birddex
          </span>
          <button className="btn btn-ghost" onClick={onClose} aria-label="Close">
            <X size={18} />
          </button>
        </div>

        {img ? (
          <img className="thumb" src={img} alt={species.common_name} style={{ height: 220, marginBottom: 14 }} />
        ) : (
          <div className="thumb" style={{ height: 180, display: 'grid', placeItems: 'center', marginBottom: 14 }}>
            <BookOpen size={36} color="#607887" />
          </div>
        )}

        <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6, marginBottom: 10 }}>
          {species.discovered ? (
            <span className="pill pill-teal">
              <CheckCircle2 size={13} /> Discovered
            </span>
          ) : (
            <span className="pill">Not yet discovered</span>
          )}
          <span className={`pill ${species.audio_supported ? 'pill-teal' : 'pill-warm'}`}>
            {species.audio_supported ? <AudioLines size={13} /> : <Camera size={13} />}
            {species.audio_supported ? 'Photo + Call' : 'Photo only'}
          </span>
          {species.sensitive && (
            <span className="pill pill-coral">
              <Shield size={13} /> Sensitive — location protected
            </span>
          )}
        </div>

        <h2 style={{ fontSize: 26 }}>{species.common_name}</h2>
        <p className="muted italic" style={{ marginBottom: 16 }}>{species.scientific_name}</p>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          <InfoRow icon={<BookOpen size={16} />} title="About this bird" body={species.description} />
          <InfoRow icon={<Trees size={16} />} title="Habitat & where to look" body={species.habitat} />
          <InfoRow icon={<Globe2 size={16} />} title="Origin" body={species.origin} />
          <InfoRow icon={<PlaneTakeoff size={16} />} title="Migration" body={species.migration} />
        </div>

        {!species.discovered && (
          <div className="card" style={{ background: 'var(--frost)', marginTop: 14, boxShadow: 'none' }}>
            <h4 style={{ marginBottom: 4 }}>Ready to discover it?</h4>
            <p className="small" style={{ marginBottom: 12 }}>
              Species unlock in your Birddex when identified from a real photo or bird call.
            </p>
            <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
              <button className="btn btn-primary" onClick={() => { onClose(); onGoIdentify(); }}>
                <Camera size={16} /> Identify Photo
              </button>
              {species.audio_supported && (
                <button className="btn btn-secondary" onClick={() => { onClose(); onGoHear(); }}>
                  <AudioLines size={16} /> Listen
                </button>
              )}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}

function InfoRow({ icon, title, body }: { icon: React.ReactNode; title: string; body: string }) {
  return (
    <div style={{ background: 'var(--frost-light)', border: '1px solid var(--border)', borderRadius: 16, padding: 12, display: 'flex', gap: 10 }}>
      <span style={{ color: 'var(--arctic-teal-dark)', marginTop: 2 }}>{icon}</span>
      <div>
        <div style={{ fontWeight: 600, fontSize: 13.5, marginBottom: 3 }}>{title}</div>
        <p className="small" style={{ color: 'var(--deep-fjord)', lineHeight: 1.45 }}>{body}</p>
      </div>
    </div>
  );
}

export { Compass };
