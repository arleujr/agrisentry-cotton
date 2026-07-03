import type { GeoJsonGeometry } from '@/types/domain';

export interface EditorPoint {
  x: number;
  y: number;
}

export function editorPointsToPolygon(points: EditorPoint[]): GeoJsonGeometry | null {
  if (points.length < 3) return null;
  const longitudeBase = -45.0;
  const latitudeBase = -15.0;
  const longitudeSpan = 0.01;
  const latitudeSpan = 0.01;
  const coordinates = points.map((point) => [
    longitudeBase + (point.x / 100) * longitudeSpan,
    latitudeBase + ((100 - point.y) / 100) * latitudeSpan,
  ]);
  coordinates.push([...coordinates[0]!]);
  return { type: 'Polygon', coordinates: [coordinates] };
}

export function geometryToEditorPoints(geometry: GeoJsonGeometry | null | undefined): EditorPoint[] {
  if (!geometry || geometry.type !== 'Polygon' || !Array.isArray(geometry.coordinates)) return [];
  const ring = geometry.coordinates[0];
  if (!Array.isArray(ring)) return [];
  const points = ring.slice(0, -1).filter(Array.isArray) as number[][];
  if (!points.length) return [];
  const longitudes = points.map((point) => point[0] ?? 0);
  const latitudes = points.map((point) => point[1] ?? 0);
  const minLng = Math.min(...longitudes);
  const maxLng = Math.max(...longitudes);
  const minLat = Math.min(...latitudes);
  const maxLat = Math.max(...latitudes);
  const lngSpan = maxLng - minLng || 1;
  const latSpan = maxLat - minLat || 1;
  return points.map((point) => ({
    x: (((point[0] ?? minLng) - minLng) / lngSpan) * 70 + 15,
    y: (1 - ((point[1] ?? minLat) - minLat) / latSpan) * 70 + 15,
  }));
}
