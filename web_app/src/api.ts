import type {
  IdentificationResponse,
  ProfileSummary,
  SightingRecord,
  SpeciesEntry,
  UserProfile,
} from './types';

export function getDefaultApiUrl(): string {
  const saved = localStorage.getItem('birdsight_api_url');
  if (saved) return saved;
  const host = window.location.hostname || 'localhost';
  return `http://${host}:8000`;
}

export function resolveImg(baseUrl: string, raw: string | null | undefined): string | null {
  if (!raw) return null;
  if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
  const clean = baseUrl.replace(/\/+$/, '');
  return `${clean}${raw.startsWith('/') ? '' : '/'}${raw}`;
}

export function distanceKm(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const R = 6371;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLon = ((lon2 - lon1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLon / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

export function formatDistance(km: number): string {
  if (km < 1) return `${Math.round(km * 1000)} m away`;
  if (km < 10) return `${km.toFixed(1)} km away`;
  return `${Math.round(km)} km away`;
}

class ApiClient {
  constructor(
    private baseUrl: string,
    private token: string | null,
  ) {}

  private url(path: string): string {
    return `${this.baseUrl.replace(/\/+$/, '')}${path}`;
  }

  private headers(json = true): HeadersInit {
    const h: Record<string, string> = {};
    if (json) h['Content-Type'] = 'application/json';
    if (this.token) h['Authorization'] = `Bearer ${this.token}`;
    return h;
  }

  private async request<T>(path: string, init: RequestInit = {}): Promise<T> {
    const res = await fetch(this.url(path), init);
    const body = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw new Error(body?.detail || `Request failed (${res.status})`);
    }
    return body as T;
  }

  signup(display_name: string, email: string, password: string) {
    return this.request<{ access_token: string; user: UserProfile }>('/api/v1/auth/signup', {
      method: 'POST',
      headers: this.headers(),
      body: JSON.stringify({ display_name, email, password }),
    });
  }

  login(email: string, password: string) {
    return this.request<{ access_token: string; user: UserProfile }>('/api/v1/auth/login', {
      method: 'POST',
      headers: this.headers(),
      body: JSON.stringify({ email, password }),
    });
  }

  getMe() {
    return this.request<UserProfile>('/api/v1/auth/me', { headers: this.headers(false) });
  }

  fetchSpecies() {
    return this.request<{ total: number; discovered_count: number; species: SpeciesEntry[] }>(
      '/api/v1/species',
      { headers: this.headers(false) },
    );
  }

  addDiscovery(species_code: string, source: 'image' | 'audio', confidence?: number) {
    return this.request<{ newly_awarded_badges: { title: string }[] }>(
      '/api/v1/birddex/discoveries',
      {
        method: 'POST',
        headers: this.headers(),
        body: JSON.stringify({ species_code, source, confidence }),
      },
    );
  }

  identifyImage(file: File) {
    const fd = new FormData();
    fd.append('file', file);
    return this.request<IdentificationResponse>('/api/v1/identify/image', {
      method: 'POST',
      headers: this.headers(false),
      body: fd,
    });
  }

  identifyAudio(blob: Blob, filename = 'recording.webm') {
    const fd = new FormData();
    fd.append('file', blob, filename);
    return this.request<IdentificationResponse>('/api/v1/identify/audio', {
      method: 'POST',
      headers: this.headers(false),
      body: fd,
    });
  }

  fetchSightings() {
    return this.request<SightingRecord[]>('/api/v1/sightings', {
      headers: this.headers(false),
    });
  }

  submitSighting(payload: {
    species_code: string;
    source: 'image_ai' | 'audio_ai';
    confidence?: number;
    latitude: number;
    longitude: number;
    location_label?: string;
    habitat_tag?: string;
  }) {
    return this.request<{ sighting: SightingRecord; newly_awarded_badges: { title: string }[] }>(
      '/api/v1/sightings',
      {
        method: 'POST',
        headers: this.headers(),
        body: JSON.stringify(payload),
      },
    );
  }

  fetchProfile() {
    return this.request<ProfileSummary>('/api/v1/profile', {
      headers: this.headers(false),
    });
  }
}

export function createApi(baseUrl: string, token: string | null) {
  return new ApiClient(baseUrl, token);
}
