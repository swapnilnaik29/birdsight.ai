export interface UserProfile {
  id: string;
  display_name: string;
  email: string;
  created_at: string;
  updated_at: string;
}

export interface SpeciesEntry {
  model_index: number;
  species_code: string;
  common_name: string;
  scientific_name: string;
  sensitive: boolean;
  audio_supported: boolean;
  description: string;
  habitat: string;
  origin: string;
  migration: string;
  image_url: string | null;
  discovered: boolean;
  discovered_at: string | null;
  discovery_source: string | null;
}

export interface PredictionCandidate {
  species_code: string | null;
  common_name: string;
  scientific_name: string;
  confidence: number;
  sensitive: boolean;
  in_collection: boolean;
  time_window_s: number[] | null;
  image_url: string | null;
}

export interface IdentificationResponse {
  source: 'image' | 'audio';
  top1: PredictionCandidate | null;
  candidates?: PredictionCandidate[];
  top3?: PredictionCandidate[];
  status: 'confident' | 'uncertain' | 'no_detection';
  message: string | null;
  newly_awarded_badges?: { code: string; title: string }[];
}

export interface SightingRecord {
  id: string;
  species_code: string;
  common_name: string;
  scientific_name: string;
  source: string;
  observed_at: string;
  approx_latitude: number | null;
  approx_longitude: number | null;
  location_label: string;
  habitat_tag: string | null;
  is_sensitive: boolean;
  location_suppressed: boolean;
  image_url: string | null;
}

export interface BadgeRecord {
  code: string;
  title: string;
  description: string;
  icon_key: string;
  threshold: number;
  current_value: number;
  earned: boolean;
}

export interface ProfileSummary {
  user: UserProfile;
  birddex_discovered: number;
  birddex_total: number;
  sightings_submitted: number;
  hear_sessions_count: number;
  badges_earned: number;
  badges_total: number;
  badges: BadgeRecord[];
}
