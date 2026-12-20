import { useEffect, useMemo, useRef, useState } from 'react';
import {
  AudioLines,
  BookmarkPlus,
  BookOpen,
  Camera,
  CheckCircle2,
  Compass,
  Feather,
  Home,
  LogOut,
  MapPin,
  Mic,
  Search,
  Server,
  Shield,
  Square,
  Upload,
  User,
  Wind,
} from 'lucide-react';
import { createApi, distanceKm, formatDistance, getDefaultApiUrl, resolveImg } from './api';
import { ExploreView } from './components/ExploreView';
import { ShareSightingModal } from './components/ShareSightingModal';
import { SpeciesDetailModal } from './components/SpeciesDetailModal';
import type {
  IdentificationResponse,
  PredictionCandidate,
  ProfileSummary,
  SightingRecord,
  SpeciesEntry,
  UserProfile,
} from './types';

type Tab = 'home' | 'identify' | 'hear' | 'birddex' | 'explore' | 'profile';
const MAX_AUDIO_SECONDS = 10;

export default function App() {
  const [baseUrl, setBaseUrl] = useState(getDefaultApiUrl);
  const [token, setToken] = useState<string | null>(() => localStorage.getItem('birdsight_token'));
  const [user, setUser] = useState<UserProfile | null>(null);
  const [authReady, setAuthReady] = useState(false);
  const [tab, setTab] = useState<Tab>('home');

  const [species, setSpecies] = useState<SpeciesEntry[]>([]);
  const [discoveredCount, setDiscoveredCount] = useState(0);
  const [sightings, setSightings] = useState<SightingRecord[]>([]);
  const [profile, setProfile] = useState<ProfileSummary | null>(null);

  const [selectedSpecies, setSelectedSpecies] = useState<SpeciesEntry | null>(null);
  const [sharePayload, setSharePayload] = useState<{
    candidate: PredictionCandidate;
    source: 'image_ai' | 'audio_ai';
  } | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  const api = useMemo(() => createApi(baseUrl, token), [baseUrl, token]);

  const showToast = (msg: string) => {
    setToast(msg);
    setTimeout(() => setToast(null), 3600);
  };

  const refreshData = async () => {
    try {
      const [sp, si] = await Promise.all([api.fetchSpecies(), api.fetchSightings()]);
      setSpecies(sp.species);
      setDiscoveredCount(sp.discovered_count);
      setSightings(si);
      if (token) {
        const pf = await api.fetchProfile().catch(() => null);
        if (pf) setProfile(pf);
      }
    } catch {
      // Keep current state cleanly on transient error.
    }
  };

  useEffect(() => {
    if (!token) {
      setAuthReady(true);
      return;
    }
    api
      .getMe()
      .then((u) => {
        setUser(u);
        setAuthReady(true);
      })
      .catch(() => {
        localStorage.removeItem('birdsight_token');
        setToken(null);
        setAuthReady(true);
      });
  }, []);

  useEffect(() => {
    if (user) {
      refreshData();
    }
  }, [user, baseUrl, token]);

  const handleAuth = (tok: string, u: UserProfile) => {
    localStorage.setItem('birdsight_token', tok);
    setToken(tok);
    setUser(u);
  };

  const handleLogout = () => {
    localStorage.removeItem('birdsight_token');
    setToken(null);
    setUser(null);
    setProfile(null);
    setTab('home');
  };

  const handleSaveServerUrl = (nextUrl: string) => {
    const clean = nextUrl.trim().replace(/\/+$/, '');
    if (!clean) return;
    localStorage.setItem('birdsight_api_url', clean);
    setBaseUrl(clean);
    showToast(`Server updated to ${clean}`);
  };

  const speciesMap = useMemo(() => {
    const m: Record<string, SpeciesEntry> = {};
    species.forEach((s) => (m[s.species_code] = s));
    return m;
  }, [species]);

  if (!authReady) {
    return (
      <div style={{ minHeight: '100vh', display: 'grid', placeItems: 'center' }}>
        <p className="muted">Loading birdsight.ai...</p>
      </div>
    );
  }

  if (!user) {
    return (
      <AuthView
        baseUrl={baseUrl}
        onSaveUrl={handleSaveServerUrl}
        onAuth={handleAuth}
      />
    );
  }

  const navItems: { id: Tab; label: string; icon: React.ReactNode }[] = [
    { id: 'home', label: 'Home', icon: <Home size={18} /> },
    { id: 'identify', label: 'Identify', icon: <Camera size={18} /> },
    { id: 'hear', label: 'Hear', icon: <AudioLines size={18} /> },
    { id: 'birddex', label: 'Birddex', icon: <BookOpen size={18} /> },
    { id: 'explore', label: 'Explore', icon: <Compass size={18} /> },
    { id: 'profile', label: 'Profile', icon: <User size={18} /> },
  ];

  return (
    <div className="app-layout">
      <header className="topbar">
        <div className="topbar-inner">
          <div className="brand" onClick={() => setTab('home')}>
            <div className="brand-badge">
              <Wind size={20} />
            </div>
            birdsight.ai
          </div>
          <nav className="nav-desktop">
            {navItems.map((n) => (
              <button
                key={n.id}
                className={`nav-tab ${tab === n.id ? 'active' : ''}`}
                onClick={() => setTab(n.id)}
              >
                {n.icon}
                {n.label}
              </button>
            ))}
          </nav>
        </div>
      </header>

      <main className="main-container" key={tab}>
        {tab === 'home' && (
          <HomeView
            user={user}
            species={species}
            discoveredCount={discoveredCount}
            sightings={sightings}
            baseUrl={baseUrl}
            onNavigate={setTab}
            onOpenSpecies={setSelectedSpecies}
          />
        )}
        {tab === 'identify' && (
          <IdentifyView
            api={api}
            baseUrl={baseUrl}
            speciesMap={speciesMap}
            onSaved={async (msg) => {
              showToast(msg);
              await refreshData();
            }}
            onShare={(candidate) => setSharePayload({ candidate, source: 'image_ai' })}
          />
        )}
        {tab === 'hear' && (
          <HearModeView
            api={api}
            baseUrl={baseUrl}
            onSaved={async (msg) => {
              showToast(msg);
              await refreshData();
            }}
            onShare={(candidate) => setSharePayload({ candidate, source: 'audio_ai' })}
          />
        )}
        {tab === 'birddex' && (
          <BirddexView
            species={species}
            discoveredCount={discoveredCount}
            baseUrl={baseUrl}
            onOpenSpecies={setSelectedSpecies}
          />
        )}
        {tab === 'explore' && (
          <ExploreView
            sightings={sightings}
            speciesMap={speciesMap}
            baseUrl={baseUrl}
            onOpenSpecies={setSelectedSpecies}
          />
        )}
        {tab === 'profile' && (
          <ProfileView
            user={user}
            profile={profile}
            baseUrl={baseUrl}
            onSaveUrl={handleSaveServerUrl}
            onUpdateName={async (newName) => {
              const updated = await api.updateDisplayName(newName);
              setUser(updated);
              showToast('Display name updated.');
              await refreshData();
            }}
            onLogout={handleLogout}
          />
        )}
      </main>

      <nav className="nav-mobile">
        {navItems.map((n) => (
          <button
            key={n.id}
            className={tab === n.id ? 'active' : ''}
            onClick={() => setTab(n.id)}
          >
            {n.icon}
            <span>{n.label}</span>
          </button>
        ))}
      </nav>

      {selectedSpecies && (
        <SpeciesDetailModal
          species={selectedSpecies}
          baseUrl={baseUrl}
          onClose={() => setSelectedSpecies(null)}
          onGoIdentify={() => setTab('identify')}
          onGoHear={() => setTab('hear')}
        />
      )}

      {sharePayload && (
        <ShareSightingModal
          candidate={sharePayload.candidate}
          source={sharePayload.source}
          api={api}
          onClose={() => setSharePayload(null)}
          onShared={async (msg) => {
            showToast(msg);
            await refreshData();
          }}
        />
      )}

      {toast && <div className="toast">{toast}</div>}
    </div>
  );
}

/* ---------- Auth ---------- */
function AuthView({
  baseUrl,
  onSaveUrl,
  onAuth,
}: {
  baseUrl: string;
  onSaveUrl: (u: string) => void;
  onAuth: (t: string, u: UserProfile) => void;
}) {
  const [isSignup, setIsSignup] = useState(false);
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [showUrl, setShowUrl] = useState(false);
  const [urlDraft, setUrlDraft] = useState(baseUrl);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);
    setError(null);
    const client = createApi(baseUrl, null);
    try {
      const res = isSignup
        ? await client.signup(name.trim(), email.trim(), password)
        : await client.login(email.trim(), password);
      onAuth(res.access_token, res.user);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div style={{ minHeight: '100vh', display: 'grid', placeItems: 'center', padding: 20 }}>
      <div style={{ width: '100%', maxWidth: 420 }}>
        <div style={{ textAlign: 'center', marginBottom: 24 }}>
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: 10 }}>
            <div className="brand-badge">
              <Wind size={22} />
            </div>
            <h1 style={{ fontSize: 30 }}>birdsight.ai</h1>
          </div>
          <p className="muted" style={{ marginTop: 6 }}>Discover. Listen. Explore.</p>
        </div>

        <form className="card card-lg" onSubmit={submit} style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
          <div>
            <h2>{isSignup ? 'Create your field log' : 'Welcome back'}</h2>
            <p className="small" style={{ marginTop: 4 }}>
              {isSignup ? 'Start building your personal Birddex.' : 'Sign in to explore winter bird sightings.'}
            </p>
          </div>
          {isSignup && (
            <input className="input" placeholder="Display name" value={name} onChange={(e) => setName(e.target.value)} required />
          )}
          <input className="input" type="email" placeholder="Email" value={email} onChange={(e) => setEmail(e.target.value)} required />
          <input className="input" type="password" placeholder="Password" value={password} onChange={(e) => setPassword(e.target.value)} required minLength={isSignup ? 8 : 1} />
          {error && <div className="error-box">{error}</div>}
          <button className="btn btn-primary" type="submit" disabled={loading}>
            {loading ? 'Please wait...' : isSignup ? 'Sign Up' : 'Log In'}
          </button>
          <button type="button" className="btn btn-ghost" onClick={() => setIsSignup((v) => !v)}>
            {isSignup ? 'Already have an account? Log In' : 'New to birdsight.ai? Create an account'}
          </button>
        </form>

        <div style={{ textAlign: 'center', marginTop: 14 }}>
          <button className="chip" onClick={() => setShowUrl((v) => !v)}>
            <Server size={12} style={{ verticalAlign: -2, marginRight: 5 }} />
            Server: {baseUrl}
          </button>
          {showUrl && (
            <div style={{ display: 'flex', gap: 8, marginTop: 10 }}>
              <input className="input" value={urlDraft} onChange={(e) => setUrlDraft(e.target.value)} />
              <button className="btn btn-secondary" onClick={() => { onSaveUrl(urlDraft); setShowUrl(false); }}>
                Save
              </button>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

/* ---------- Home ---------- */
function HomeView({
  user,
  species,
  discoveredCount,
  sightings,
  baseUrl,
  onNavigate,
  onOpenSpecies,
}: {
  user: UserProfile;
  species: SpeciesEntry[];
  discoveredCount: number;
  sightings: SightingRecord[];
  baseUrl: string;
  onNavigate: (t: Tab) => void;
  onOpenSpecies: (s: SpeciesEntry) => void;
}) {
  const firstName = user.display_name.split(' ')[0] || 'Explorer';
  const hour = new Date().getHours();
  const greeting = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
  const total = species.length || 25;
  const pct = total > 0 ? Math.round((discoveredCount / total) * 100) : 0;
  const recentDisc = species.filter((s) => s.discovered).slice(0, 4);
  const featured = species.slice(0, 4);
  const nearPune = [...sightings]
    .filter((s) => !s.location_suppressed && s.approx_latitude != null && s.approx_longitude != null)
    .sort(
      (a, b) =>
        distanceKm(18.5204, 73.8567, a.approx_latitude!, a.approx_longitude!) -
        distanceKm(18.5204, 73.8567, b.approx_latitude!, b.approx_longitude!),
    )
    .slice(0, 3);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 22 }}>
      <div>
        <h1 style={{ fontSize: 28 }}>{greeting}, {firstName}</h1>
        <p className="muted" style={{ marginTop: 4 }}>Quiet winter wetlands, 25 supported species.</p>
      </div>

      <div className="quick-grid">
        <div className="quick-card primary" onClick={() => onNavigate('identify')}>
          <Camera size={24} />
          <strong>Identify</strong>
          <span style={{ fontSize: 12, opacity: 0.85 }}>Photo</span>
        </div>
        <div className="quick-card soft" onClick={() => onNavigate('hear')}>
          <AudioLines size={24} />
          <strong>Hear Mode</strong>
          <span className="small">Listen</span>
        </div>
        <div className="quick-card surface" onClick={() => onNavigate('explore')}>
          <Compass size={24} />
          <strong>Explore</strong>
          <span className="small">Sightings</span>
        </div>
      </div>

      <div className="card" style={{ cursor: 'pointer' }} onClick={() => onNavigate('birddex')}>
        <div style={{ display: 'flex', alignItems: 'center', marginBottom: 10 }}>
          <BookOpen size={20} color="#398a87" style={{ marginRight: 8 }} />
          <h3>Your Birddex</h3>
          <span style={{ marginLeft: 'auto', fontWeight: 700, fontSize: 13, color: 'var(--arctic-teal-dark)' }}>
            {discoveredCount} / {total} discovered
          </span>
        </div>
        <div className="progress-track">
          <div className="progress-fill" style={{ width: `${pct}%` }} />
        </div>
        <p className="small" style={{ marginTop: 8 }}>
          {discoveredCount === 0
            ? 'Identify a bird photo or record a call to unlock your first species.'
            : 'Keep observing respectfully to unlock field badges.'}
        </p>
      </div>

      <section>
        <div className="section-head">
          <div>
            <h3>Winter Field Picks</h3>
            <p className="small">Explore the 25-species guide</p>
          </div>
          <button className="btn btn-ghost" onClick={() => onNavigate('birddex')}>View all</button>
        </div>
        <div className="species-grid">
          {featured.map((s) => (
            <div key={s.species_code} className="card" style={{ padding: 12, cursor: 'pointer' }} onClick={() => onOpenSpecies(s)}>
              {resolveImg(baseUrl, s.image_url) && (
                <img className="thumb" src={resolveImg(baseUrl, s.image_url)!} alt={s.common_name} style={{ height: 130, marginBottom: 8 }} />
              )}
              <div style={{ fontWeight: 700, fontSize: 14 }}>{s.common_name}</div>
              <div className="small italic">{s.scientific_name}</div>
            </div>
          ))}
        </div>
      </section>

      <section>
        <div className="section-head">
          <div>
            <h3>Birds Near You</h3>
            <p className="small">Recent sightings around Pune habitats</p>
          </div>
          <button className="btn btn-ghost" onClick={() => onNavigate('explore')}>Open map</button>
        </div>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          {nearPune.map((s) => {
            const d = distanceKm(18.5204, 73.8567, s.approx_latitude!, s.approx_longitude!);
            const img = resolveImg(baseUrl, s.image_url);
            return (
              <div
                key={s.id}
                className="card"
                style={{ padding: 12, display: 'flex', alignItems: 'center', gap: 12, cursor: 'pointer' }}
                onClick={() => onNavigate('explore')}
              >
                {img && <img className="thumb" src={img} alt={s.common_name} style={{ width: 48, height: 48, flexShrink: 0 }} />}
                <div style={{ flex: 1, minWidth: 0 }}>
                  <div style={{ fontWeight: 700, fontSize: 14 }}>{s.common_name}</div>
                  <div className="small">{s.location_label}</div>
                </div>
                <span className="pill pill-teal">{formatDistance(d)}</span>
              </div>
            );
          })}
        </div>
      </section>

      <section>
        <div className="section-head">
          <div>
            <h3>Recent Discoveries</h3>
            <p className="small">Your latest Birddex entries</p>
          </div>
        </div>
        {recentDisc.length === 0 ? (
          <div className="card" style={{ textAlign: 'center', padding: 28 }}>
            <Feather size={28} color="#398a87" style={{ marginBottom: 8 }} />
            <h4>No discoveries yet</h4>
            <p className="small" style={{ marginTop: 4 }}>
              Use Identify or Hear Mode to unlock your first bird.
            </p>
          </div>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {recentDisc.map((s) => (
              <div
                key={s.species_code}
                className="card"
                style={{ padding: 12, display: 'flex', alignItems: 'center', gap: 12, cursor: 'pointer' }}
                onClick={() => onOpenSpecies(s)}
              >
                {resolveImg(baseUrl, s.image_url) && (
                  <img className="thumb" src={resolveImg(baseUrl, s.image_url)!} alt={s.common_name} style={{ width: 48, height: 48, flexShrink: 0 }} />
                )}
                <div style={{ flex: 1 }}>
                  <div style={{ fontWeight: 700, fontSize: 14 }}>{s.common_name}</div>
                  <div className="small italic">{s.scientific_name}</div>
                </div>
                <span className="pill pill-teal"><CheckCircle2 size={12} /> Logged</span>
              </div>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}

/* ---------- Identify ---------- */
function IdentifyView({
  api,
  baseUrl,
  speciesMap,
  onSaved,
  onShare,
}: {
  api: ReturnType<typeof createApi>;
  baseUrl: string;
  speciesMap: Record<string, SpeciesEntry>;
  onSaved: (msg: string) => void;
  onShare: (c: PredictionCandidate) => void;
}) {
  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<IdentificationResponse | null>(null);
  const inputRef = useRef<HTMLInputElement | null>(null);

  const pickFile = (f: File | undefined) => {
    if (!f) return;
    setFile(f);
    setPreview(URL.createObjectURL(f));
    setResult(null);
    setError(null);
  };

  const analyze = async () => {
    if (!file) return;
    setLoading(true);
    setError(null);
    try {
      const res = await api.identifyImage(file);
      setResult(res);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  };

  const save = async (c: PredictionCandidate) => {
    if (!c.species_code) return;
    try {
      const res = await api.addDiscovery(c.species_code, 'image', c.confidence);
      const badge = res.newly_awarded_badges?.[0]?.title;
      onSaved(badge ? `Saved ${c.common_name}! Badge unlocked: ${badge}` : `Saved ${c.common_name} to Birddex.`);
    } catch (e) {
      setError((e as Error).message);
    }
  };

  const top1 = result?.top1;
  const info = top1?.species_code ? speciesMap[top1.species_code] : undefined;
  const matchImg = top1 ? resolveImg(baseUrl, top1.image_url) || resolveImg(baseUrl, info?.image_url) : null;

  return (
    <div style={{ maxWidth: 640, margin: '0 auto', display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div>
        <h1 style={{ fontSize: 24 }}>Identify Bird</h1>
        <p className="muted">Upload or take a bird photo to identify supported Birddex species.</p>
      </div>

      <div
        className="card"
        style={{ padding: 14, textAlign: 'center', cursor: 'pointer' }}
        onClick={() => inputRef.current?.click()}
      >
        <input
          ref={inputRef}
          type="file"
          accept="image/*"
          capture="environment"
          hidden
          onChange={(e) => pickFile(e.target.files?.[0])}
        />
        {preview ? (
          <img className="thumb" src={preview} alt="Preview" style={{ height: 260 }} />
        ) : (
          <div style={{ padding: '44px 16px', display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8 }}>
            <div className="brand-badge" style={{ width: 56, height: 56, borderRadius: '50%' }}>
              <Upload size={24} />
            </div>
            <strong>Tap to upload or take a photo</strong>
            <span className="small">Supports JPG, PNG, and WebP</span>
          </div>
        )}
      </div>

      <button className="btn btn-primary" disabled={!file || loading} onClick={analyze}>
        <Camera size={18} />
        {loading ? 'Analyzing photo...' : 'Identify Species'}
      </button>

      {error && <div className="error-box">{error}</div>}

      {result && (!top1 || result.status === 'no_detection' || !top1.in_collection) && (
        <div className="card" style={{ textAlign: 'center' }}>
          <h4>No matching Birddex bird</h4>
          <p className="small" style={{ marginTop: 4 }}>{result.message || 'Try a clearer angle.'}</p>
        </div>
      )}

      {top1 && result?.status !== 'no_detection' && top1.in_collection && (
        <div className="card card-lg" style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
          {matchImg && <img className="thumb" src={matchImg} alt={top1.common_name} style={{ height: 220 }} />}
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            <span className={`pill ${result?.status === 'confident' ? 'pill-teal' : 'pill-warm'}`}>
              {result?.status === 'confident' ? 'Identified' : 'Possible match'}
            </span>
            {top1.sensitive && (
              <span className="pill pill-coral">
                <Shield size={13} /> Sensitive species
              </span>
            )}
          </div>
          <div>
            <h2>{top1.common_name}</h2>
            <p className="muted italic">{top1.scientific_name}</p>
          </div>
          {info && (
            <div className="card" style={{ background: 'var(--frost-light)', boxShadow: 'none', padding: 14 }}>
              <h4 style={{ marginBottom: 4 }}>Birddex Info</h4>
              <p className="small" style={{ color: 'var(--deep-fjord)' }}>{info.description}</p>
            </div>
          )}
          <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
            <button className="btn btn-primary" style={{ flex: 1 }} onClick={() => save(top1)}>
              <BookmarkPlus size={17} /> Save to Birddex
            </button>
            <button className="btn btn-secondary" style={{ flex: 1 }} onClick={() => onShare(top1)}>
              <MapPin size={17} /> Share Sighting
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

/* ---------- Hear Mode (10s limit) ---------- */
function HearModeView({
  api,
  baseUrl,
  onSaved,
  onShare,
}: {
  api: ReturnType<typeof createApi>;
  baseUrl: string;
  onSaved: (msg: string) => void;
  onShare: (c: PredictionCandidate) => void;
}) {
  const [phase, setPhase] = useState<'idle' | 'listening' | 'processing' | 'results'>('idle');
  const [elapsed, setElapsed] = useState(0);
  const [error, setError] = useState<string | null>(null);
  const [candidates, setCandidates] = useState<PredictionCandidate[]>([]);

  const recorderRef = useRef<MediaRecorder | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const timerRef = useRef<number | null>(null);

  const stopRecording = () => {
    if (timerRef.current) {
      window.clearInterval(timerRef.current);
      timerRef.current = null;
    }
    if (recorderRef.current && recorderRef.current.state !== 'inactive') {
      recorderRef.current.stop();
    }
  };

  const startListening = async () => {
    setError(null);
    setCandidates([]);
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const rec = new MediaRecorder(stream);
      chunksRef.current = [];
      rec.ondataavailable = (e) => {
        if (e.data.size > 0) chunksRef.current.push(e.data);
      };
      rec.onstop = async () => {
        stream.getTracks().forEach((t) => t.stop());
        setPhase('processing');
        const blob = new Blob(chunksRef.current, { type: rec.mimeType || 'audio/webm' });
        try {
          const res = await api.identifyAudio(blob, 'recording.webm');
          const list = (res.candidates || res.top3 || []).filter((c) => c.in_collection && c.species_code);
          setCandidates(list);
          setPhase('results');
        } catch (e) {
          setError((e as Error).message);
          setPhase('idle');
        }
      };
      recorderRef.current = rec;
      rec.start();
      setElapsed(0);
      setPhase('listening');
      timerRef.current = window.setInterval(() => {
        setElapsed((prev) => {
          const next = prev + 1;
          if (next >= MAX_AUDIO_SECONDS) {
            stopRecording();
            return MAX_AUDIO_SECONDS;
          }
          return next;
        });
      }, 1000);
    } catch {
      setError('Microphone permission is needed to listen for bird calls.');
    }
  };

  useEffect(() => () => stopRecording(), []);

  const save = async (c: PredictionCandidate) => {
    if (!c.species_code) return;
    try {
      const res = await api.addDiscovery(c.species_code, 'audio', c.confidence);
      const badge = res.newly_awarded_badges?.[0]?.title;
      onSaved(badge ? `Saved ${c.common_name}! Badge unlocked: ${badge}` : `Saved ${c.common_name} to Birddex.`);
    } catch (e) {
      setError((e as Error).message);
    }
  };

  return (
    <div style={{ maxWidth: 640, margin: '0 auto', display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div className="card card-lg" style={{ textAlign: 'center' }}>
        <h2>{phase === 'listening' ? 'Listening for bird calls...' : phase === 'processing' ? 'Analyzing recording...' : 'Listen for nearby species'}</h2>
        <p className="small" style={{ marginTop: 6, marginBottom: 16 }}>
          Record up to 10 seconds. Each possible bird detection appears in its own card.
        </p>

        <div className="waveform">
          {Array.from({ length: 11 }).map((_, i) => (
            <div
              key={i}
              className={`wave-bar ${phase === 'listening' ? 'active' : ''}`}
              style={{ animationDelay: `${i * 90}ms` }}
            />
          ))}
        </div>

        {phase === 'listening' && (
          <div style={{ margin: '10px 0 14px' }}>
            <span className="pill pill-teal" style={{ marginBottom: 8 }}>
              Recording • {elapsed}s / {MAX_AUDIO_SECONDS}s
            </span>
            <div className="progress-track">
              <div className="progress-fill" style={{ width: `${(elapsed / MAX_AUDIO_SECONDS) * 100}%` }} />
            </div>
          </div>
        )}

        <button
          className="btn btn-primary"
          style={{ width: '100%', marginTop: 12 }}
          disabled={phase === 'processing'}
          onClick={phase === 'listening' ? stopRecording : startListening}
        >
          {phase === 'listening' ? <Square size={17} /> : <Mic size={18} />}
          {phase === 'listening'
            ? 'Stop & Analyze'
            : phase === 'processing'
              ? 'Analyzing...'
              : 'Start Listening (max 10s)'}
        </button>
      </div>

      {error && <div className="error-box">{error}</div>}

      {phase === 'results' && candidates.length === 0 && (
        <div className="card" style={{ textAlign: 'center' }}>
          <h4>No Birddex calls detected</h4>
          <p className="small" style={{ marginTop: 4 }}>Try recording closer in a quieter spot.</p>
        </div>
      )}

      {candidates.length > 0 && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
          <div className="section-head" style={{ marginBottom: 0 }}>
            <div>
              <h3>Possible Detections ({candidates.length})</h3>
              <p className="small">Detected from audio — not verified observations</p>
            </div>
          </div>
          {candidates.map((c) => {
            const img = resolveImg(baseUrl, c.image_url);
            return (
              <div key={`${c.species_code}-${c.common_name}`} className="card" style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                  {img && <img className="thumb" src={img} alt={c.common_name} style={{ width: 64, height: 64, flexShrink: 0 }} />}
                  <div style={{ flex: 1 }}>
                    <div style={{ fontWeight: 700, fontSize: 16 }}>{c.common_name}</div>
                    <div className="small italic">{c.scientific_name}</div>
                  </div>
                  <span className="pill pill-warm">Possible match</span>
                </div>
                <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', justifyContent: 'flex-end' }}>
                  <button className="btn btn-secondary" onClick={() => onShare(c)}>
                    <MapPin size={15} /> Share Sighting
                  </button>
                  <button className="btn btn-primary" onClick={() => save(c)}>
                    <BookmarkPlus size={15} /> Save to Birddex
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}

/* ---------- Birddex ---------- */
function BirddexView({
  species,
  discoveredCount,
  baseUrl,
  onOpenSpecies,
}: {
  species: SpeciesEntry[];
  discoveredCount: number;
  baseUrl: string;
  onOpenSpecies: (s: SpeciesEntry) => void;
}) {
  const [q, setQ] = useState('');
  const [filter, setFilter] = useState<'all' | 'discovered' | 'undiscovered' | 'sensitive' | 'audio'>('all');

  const filtered = species.filter((s) => {
    const hay = `${s.common_name} ${s.scientific_name}`.toLowerCase();
    if (q.trim() && !hay.includes(q.trim().toLowerCase())) return false;
    if (filter === 'discovered') return s.discovered;
    if (filter === 'undiscovered') return !s.discovered;
    if (filter === 'sensitive') return s.sensitive;
    if (filter === 'audio') return s.audio_supported;
    return true;
  });

  const total = species.length || 25;
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <h1 style={{ fontSize: 24 }}>Birddex</h1>

      <div className="card" style={{ padding: 16 }}>
        <div style={{ display: 'flex', marginBottom: 8 }}>
          <strong>{discoveredCount} / {total} discovered</strong>
          <span style={{ marginLeft: 'auto', color: 'var(--arctic-teal-dark)', fontWeight: 700, fontSize: 13 }}>
            {Math.round((discoveredCount / total) * 100)}%
          </span>
        </div>
        <div className="progress-track">
          <div className="progress-fill" style={{ width: `${(discoveredCount / total) * 100}%` }} />
        </div>
      </div>

      <div style={{ position: 'relative' }}>
        <Search size={17} color="#607887" style={{ position: 'absolute', left: 14, top: 13 }} />
        <input
          className="input"
          style={{ paddingLeft: 40 }}
          placeholder="Search common or scientific name..."
          value={q}
          onChange={(e) => setQ(e.target.value)}
        />
      </div>

      <div className="chip-row">
        {[
          ['all', `All (${total})`],
          ['discovered', `Discovered (${discoveredCount})`],
          ['undiscovered', 'Undiscovered'],
          ['sensitive', 'Sensitive'],
          ['audio', 'Call ID'],
        ].map(([id, label]) => (
          <button key={id} className={`chip ${filter === id ? 'active' : ''}`} onClick={() => setFilter(id as typeof filter)}>
            {label}
          </button>
        ))}
      </div>

      <div className="species-grid">
        {filtered.map((s) => {
          const img = resolveImg(baseUrl, s.image_url);
          return (
            <div
              key={s.species_code}
              className="card"
              style={{
                padding: 12,
                cursor: 'pointer',
                borderColor: s.discovered ? 'rgba(79,174,170,0.65)' : undefined,
              }}
              onClick={() => onOpenSpecies(s)}
            >
              {img ? (
                <img className="thumb" src={img} alt={s.common_name} style={{ height: 135, marginBottom: 8 }} />
              ) : (
                <div className="thumb" style={{ height: 135, marginBottom: 8 }} />
              )}
              <div style={{ display: 'flex', alignItems: 'center', marginBottom: 2 }}>
                <span className="small">#{String(s.model_index + 1).padStart(2, '0')}</span>
                <span style={{ marginLeft: 'auto' }}>
                  {s.discovered ? <CheckCircle2 size={15} color="#398a87" /> : s.sensitive ? <Shield size={14} color="#f39a8b" /> : null}
                </span>
              </div>
              <div style={{ fontWeight: 700, fontSize: 14, color: s.discovered ? 'var(--deep-fjord)' : 'var(--slate)' }}>
                {s.common_name}
              </div>
              <div className="small italic">{s.scientific_name}</div>
            </div>
          );
        })}
      </div>
    </div>
  );
}

/* ---------- Profile ---------- */
function ProfileView({
  user,
  profile,
  baseUrl,
  onSaveUrl,
  onUpdateName,
  onLogout,
}: {
  user: UserProfile;
  profile: ProfileSummary | null;
  baseUrl: string;
  onSaveUrl: (u: string) => void;
  onUpdateName: (name: string) => Promise<void>;
  onLogout: () => void;
}) {
  const [urlDraft, setUrlDraft] = useState(baseUrl);
  const [editingName, setEditingName] = useState(false);
  const [nameDraft, setNameDraft] = useState(user.display_name);
  const [savingName, setSavingName] = useState(false);

  const saveName = async () => {
    const clean = nameDraft.trim();
    if (clean.length < 2) return;
    setSavingName(true);
    try {
      await onUpdateName(clean);
      setEditingName(false);
    } finally {
      setSavingName(false);
    }
  };
  return (
    <div style={{ maxWidth: 680, margin: '0 auto', display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div className="section-head" style={{ marginBottom: 0 }}>
        <h1>Profile & Badges</h1>
        <button className="btn btn-secondary" onClick={onLogout}>
          <LogOut size={16} /> Log Out
        </button>
      </div>

      <div className="card" style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
        <div
          style={{
            width: 56,
            height: 56,
            borderRadius: '50%',
            background: 'var(--frost)',
            display: 'grid',
            placeItems: 'center',
            fontWeight: 800,
            fontSize: 22,
            color: 'var(--arctic-teal-dark)',
            flexShrink: 0,
          }}
        >
          {(user.display_name[0] || 'B').toUpperCase()}
        </div>
        <div style={{ flex: 1, minWidth: 0 }}>
          {editingName ? (
            <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
              <input
                className="input"
                value={nameDraft}
                onChange={(e) => setNameDraft(e.target.value)}
                style={{ flex: 1, minWidth: 160 }}
              />
              <button className="btn btn-primary" disabled={savingName || nameDraft.trim().length < 2} onClick={saveName}>
                {savingName ? 'Saving...' : 'Save'}
              </button>
              <button className="btn btn-secondary" onClick={() => { setEditingName(false); setNameDraft(user.display_name); }}>
                Cancel
              </button>
            </div>
          ) : (
            <>
              <h2>{user.display_name}</h2>
              <p className="small">{user.email}</p>
            </>
          )}
        </div>
        {!editingName && (
          <button
            className="btn btn-secondary"
            onClick={() => {
              setNameDraft(user.display_name);
              setEditingName(true);
            }}
          >
            Edit name
          </button>
        )}
      </div>

      {profile && (
        <>
          <div className="quick-grid">
            <div className="card" style={{ textAlign: 'center' }}>
              <h2>{profile.birddex_discovered}/{profile.birddex_total}</h2>
              <span className="small">Birddex</span>
            </div>
            <div className="card" style={{ textAlign: 'center' }}>
              <h2>{profile.sightings_submitted}</h2>
              <span className="small">Sightings</span>
            </div>
            <div className="card" style={{ textAlign: 'center' }}>
              <h2>{profile.badges_earned}/{profile.badges_total}</h2>
              <span className="small">Badges</span>
            </div>
          </div>

          <h3>Field Badges</h3>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {profile.badges.map((b) => (
              <div
                key={b.code}
                className="card"
                style={{
                  background: b.earned ? 'var(--buttercream-bg)' : 'var(--white)',
                  borderColor: b.earned ? 'var(--buttercream)' : 'var(--border)',
                }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 4 }}>
                  <strong>{b.title}</strong>
                  <span className="small" style={{ fontWeight: 700, color: b.earned ? 'var(--arctic-teal-dark)' : 'var(--slate)' }}>
                    {b.earned ? 'Earned' : `${b.current_value}/${b.threshold}`}
                  </span>
                </div>
                <p className="small">{b.description}</p>
                {!b.earned && (
                  <div className="progress-track" style={{ marginTop: 8, height: 6 }}>
                    <div className="progress-fill" style={{ width: `${Math.min(100, (b.current_value / b.threshold) * 100)}%` }} />
                  </div>
                )}
              </div>
            ))}
          </div>
        </>
      )}

      <div className="card">
        <h4 style={{ marginBottom: 8 }}>Server Connection</h4>
        <div style={{ display: 'flex', gap: 8 }}>
          <input className="input" value={urlDraft} onChange={(e) => setUrlDraft(e.target.value)} />
          <button className="btn btn-secondary" onClick={() => onSaveUrl(urlDraft)}>Save</button>
        </div>
      </div>
    </div>
  );
}
