import { useEffect, useRef, useState } from 'react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import {
  AudioLines,
  BookOpen,
  Camera,
  List,
  LocateFixed,
  Map as MapIcon,
  MapPin,
  Navigation,
  Navigation2,
  Shield,
  X,
} from 'lucide-react';
import type { SightingRecord, SpeciesEntry } from '../types';
import { distanceKm, formatDistance, resolveImg } from '../api';

const TILE_URLS = {
  topo: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}',
  satellite: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
};

const PUNE_CENTER = { lat: 18.5204, lon: 73.8567 };

interface Props {
  sightings: SightingRecord[];
  speciesMap: Record<string, SpeciesEntry>;
  baseUrl: string;
  onOpenSpecies: (s: SpeciesEntry) => void;
}

export function ExploreView({ sightings, speciesMap, baseUrl, onOpenSpecies }: Props) {
  const mapRef = useRef<HTMLDivElement | null>(null);
  const leafletMapRef = useRef<L.Map | null>(null);
  const tileLayerRef = useRef<L.TileLayer | null>(null);
  const markersLayerRef = useRef<L.LayerGroup | null>(null);

  const [mapStyle, setMapStyle] = useState<'topo' | 'satellite'>('topo');
  const [showMap, setShowMap] = useState(true);
  const [nearMeOnly, setNearMeOnly] = useState(false);
  const [center, setCenter] = useState(PUNE_CENTER);
  const [usingGps, setUsingGps] = useState(false);
  const [selected, setSelected] = useState<SightingRecord | null>(null);

  const locateMe = (silent = false) => {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const next = { lat: pos.coords.latitude, lon: pos.coords.longitude };
        setCenter(next);
        setUsingGps(true);
        leafletMapRef.current?.setView([next.lat, next.lon], 10);
      },
      () => {
        if (!silent) {
          setCenter(PUNE_CENTER);
          leafletMapRef.current?.setView([PUNE_CENTER.lat, PUNE_CENTER.lon], 10);
        }
      },
      { timeout: 6000 },
    );
  };

  useEffect(() => {
    locateMe(true);
  }, []);

  const sorted = [...sightings].sort((a, b) => {
    const da =
      a.approx_latitude != null && a.approx_longitude != null
        ? distanceKm(center.lat, center.lon, a.approx_latitude, a.approx_longitude)
        : Infinity;
    const db =
      b.approx_latitude != null && b.approx_longitude != null
        ? distanceKm(center.lat, center.lon, b.approx_latitude, b.approx_longitude)
        : Infinity;
    return da - db;
  });

  const displayed = nearMeOnly
    ? sorted.filter((s) =>
        s.approx_latitude != null && s.approx_longitude != null
          ? distanceKm(center.lat, center.lon, s.approx_latitude, s.approx_longitude) <= 50
          : false,
      )
    : sorted;

  useEffect(() => {
    if (!showMap || !mapRef.current) return;
    if (!leafletMapRef.current) {
      const map = L.map(mapRef.current, {
        center: [center.lat, center.lon],
        zoom: 10,
        minZoom: 4,
        maxZoom: 18,
        maxBounds: [
          [5.0, 66.0],
          [38.0, 99.0],
        ],
      });
      tileLayerRef.current = L.tileLayer(TILE_URLS[mapStyle], {
        attribution: 'Tiles © Esri',
      }).addTo(map);
      markersLayerRef.current = L.layerGroup().addTo(map);
      leafletMapRef.current = map;
    }

    return () => {
      if (!showMap && leafletMapRef.current) {
        leafletMapRef.current.remove();
        leafletMapRef.current = null;
      }
    };
  }, [showMap]);

  useEffect(() => {
    if (!tileLayerRef.current || !leafletMapRef.current) return;
    tileLayerRef.current.setUrl(TILE_URLS[mapStyle]);
  }, [mapStyle]);

  useEffect(() => {
    const group = markersLayerRef.current;
    if (!group) return;
    group.clearLayers();

    displayed.forEach((s) => {
      if (s.location_suppressed || s.approx_latitude == null || s.approx_longitude == null) return;
      const img = resolveImg(baseUrl, s.image_url);
      const html = img
        ? `<div class="bird-marker"><img src="${img}" alt="${s.common_name}" /></div>`
        : `<div class="bird-marker">🐦</div>`;
      const icon = L.divIcon({
        html,
        className: '',
        iconSize: [44, 44],
        iconAnchor: [22, 22],
      });
      const marker = L.marker([s.approx_latitude, s.approx_longitude], { icon });
      marker.on('click', () => setSelected(s));
      marker.addTo(group);
    });
  }, [displayed, baseUrl, showMap]);

  const selectedSpecies = selected ? speciesMap[selected.species_code] : undefined;
  const selectedDist =
    selected && selected.approx_latitude != null && selected.approx_longitude != null
      ? distanceKm(center.lat, center.lon, selected.approx_latitude, selected.approx_longitude)
      : null;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div className="section-head">
        <div>
          <h1 style={{ fontSize: 24 }}>Explore Sightings</h1>
          <p className="muted">
            {usingGps ? 'Sorted closest to your current location' : 'Sorted closest to Pune birding habitats'}
          </p>
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          <button className="btn btn-secondary" onClick={() => locateMe(false)} title="Center near me">
            <LocateFixed size={16} />
          </button>
          <button className="btn btn-secondary" onClick={() => setShowMap((v) => !v)}>
            {showMap ? <List size={16} /> : <MapIcon size={16} />}
            {showMap ? 'List' : 'Map'}
          </button>
        </div>
      </div>

      <div className="chip-row">
        <button className={`chip ${nearMeOnly ? 'active' : ''}`} onClick={() => setNearMeOnly((v) => !v)}>
          <Navigation2 size={13} style={{ verticalAlign: -2, marginRight: 4 }} />
          {usingGps ? 'Near Me (≤50 km)' : 'Near Pune (≤50 km)'}
        </button>
        {showMap && (
          <>
            <button className={`chip ${mapStyle === 'topo' ? 'active' : ''}`} onClick={() => setMapStyle('topo')}>
              Topology
            </button>
            <button
              className={`chip ${mapStyle === 'satellite' ? 'active' : ''}`}
              onClick={() => setMapStyle('satellite')}
            >
              Satellite
            </button>
          </>
        )}
      </div>

      {showMap && <div ref={mapRef} className="map-container" />}

      <div className="section-head" style={{ marginTop: 6, marginBottom: 0 }}>
        <h3>{nearMeOnly ? `Birds Near You (${displayed.length})` : `Recent Sightings (${displayed.length})`}</h3>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(290px, 1fr))', gap: 12 }}>
        {displayed.map((s) => {
          const img = resolveImg(baseUrl, s.image_url);
          const d =
            s.approx_latitude != null && s.approx_longitude != null
              ? distanceKm(center.lat, center.lon, s.approx_latitude, s.approx_longitude)
              : null;
          return (
            <div
              key={s.id}
              className="card"
              style={{ display: 'flex', gap: 12, cursor: 'pointer', padding: 14 }}
              onClick={() => setSelected(s)}
            >
              {img ? (
                <img className="thumb" src={img} alt={s.common_name} style={{ width: 64, height: 64, flexShrink: 0 }} />
              ) : (
                <div className="thumb" style={{ width: 64, height: 64, flexShrink: 0 }} />
              )}
              <div style={{ minWidth: 0, flex: 1 }}>
                <div style={{ fontWeight: 700, fontSize: 15 }}>{s.common_name}</div>
                <div className="small" style={{ color: 'var(--deep-fjord)', marginBottom: 6 }}>
                  {s.location_label}
                </div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                  {d != null && <span className="pill pill-teal">{formatDistance(d)}</span>}
                  <span className="pill">
                    {s.source === 'audio_ai' ? <AudioLines size={12} /> : <Camera size={12} />}
                    {s.source === 'audio_ai' ? 'Call ID' : 'Photo ID'}
                  </span>
                  {s.is_sensitive && (
                    <span className="pill pill-coral">
                      <Shield size={12} /> Protected
                    </span>
                  )}
                </div>
              </div>
            </div>
          );
        })}
      </div>

      {selected && (
        <div className="modal-backdrop" onClick={() => setSelected(null)}>
          <div className="modal-card" onClick={(e) => e.stopPropagation()}>
            <div className="section-head">
              {selectedSpecies ? (
                <span className="pill pill-teal">
                  <BookOpen size={13} /> #{String(selectedSpecies.model_index + 1).padStart(2, '0')} • Birddex
                </span>
              ) : (
                <span />
              )}
              <button className="btn btn-ghost" onClick={() => setSelected(null)}>
                <X size={18} />
              </button>
            </div>
            {resolveImg(baseUrl, selected.image_url) && (
              <img
                className="thumb"
                src={resolveImg(baseUrl, selected.image_url)!}
                alt={selected.common_name}
                style={{ height: 190, marginBottom: 14 }}
              />
            )}
            <h2>{selected.common_name}</h2>
            <p className="muted italic" style={{ marginBottom: 12 }}>{selected.scientific_name}</p>

            <div className="card" style={{ background: 'var(--frost-light)', boxShadow: 'none', padding: 14, marginBottom: 12 }}>
              <div style={{ display: 'flex', gap: 6, alignItems: 'center', fontWeight: 600 }}>
                <MapPin size={16} color="#398a87" /> {selected.location_label}
              </div>
              {selectedDist != null && (
                <div className="small" style={{ color: 'var(--arctic-teal-dark)', fontWeight: 600, marginTop: 4 }}>
                  {formatDistance(selectedDist)}
                </div>
              )}
              <div className="small" style={{ marginTop: 4 }}>
                {selected.location_suppressed
                  ? 'Location protected for wildlife safety.'
                  : 'Tap Go There to open this exact spot in Google Maps.'}
              </div>
            </div>

            {selectedSpecies && (
              <div className="card" style={{ boxShadow: 'none', padding: 14, marginBottom: 14 }}>
                <h4 style={{ marginBottom: 4 }}>Birddex Info</h4>
                <p className="small" style={{ color: 'var(--deep-fjord)' }}>{selectedSpecies.description}</p>
              </div>
            )}

            <div style={{ display: 'flex', gap: 10 }}>
              {!selected.location_suppressed && selected.approx_latitude != null && selected.approx_longitude != null && (
                <a
                  className="btn btn-primary"
                  style={{ flex: 1, textDecoration: 'none' }}
                  href={`https://www.google.com/maps/search/?api=1&query=${selected.approx_latitude},${selected.approx_longitude}`}
                  target="_blank"
                  rel="noreferrer"
                >
                  <Navigation size={16} /> Go There
                </a>
              )}
              {selectedSpecies && (
                <button
                  className="btn btn-secondary"
                  style={{ flex: 1 }}
                  onClick={() => {
                    setSelected(null);
                    onOpenSpecies(selectedSpecies);
                  }}
                >
                  <BookOpen size={16} /> Birddex
                </button>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
