import { describe, expect, it } from 'vitest';

import {
  editorPointsToPolygon,
  geometryToEditorPoints,
} from '@/utils/geo';

describe('field geometry helpers', () => {
  it('requires at least three vertices', () => {
    expect(
      editorPointsToPolygon([
        { x: 10, y: 10 },
        { x: 80, y: 10 },
      ]),
    ).toBeNull();
  });

  it('creates a closed WGS84 polygon', () => {
    const polygon = editorPointsToPolygon([
      { x: 10, y: 15 },
      { x: 85, y: 20 },
      { x: 75, y: 80 },
      { x: 20, y: 75 },
    ]);

    expect(polygon?.type).toBe('Polygon');
    const ring = (polygon?.coordinates as number[][][])[0]!;
    expect(ring).toHaveLength(5);
    expect(ring[0]).toEqual(ring.at(-1));
    expect(ring.every(([longitude]) => longitude! >= -45)).toBe(true);
  });

  it('normalizes a stored polygon back into editor coordinates', () => {
    const points = geometryToEditorPoints({
      type: 'Polygon',
      coordinates: [
        [
          [-45, -15],
          [-44.99, -15],
          [-44.99, -14.99],
          [-45, -14.99],
          [-45, -15],
        ],
      ],
    });

    expect(points).toHaveLength(4);
    expect(
      points.every(
        ({ x, y }) => x >= 15 && x <= 85 && y >= 15 && y <= 85,
      ),
    ).toBe(true);
  });
});
