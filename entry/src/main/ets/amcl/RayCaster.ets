import { OccupancyMap } from './OccupancyMap';

export function raycast(map: OccupancyMap, x: number, y: number, th: number,
  maxRange: number, step: number): number {
  const c: number = Math.cos(th);
  const s: number = Math.sin(th);
  let d: number = 0.0;
  while (d < maxRange) {
    d += step;
    const mx: number = map.cellX(x + c * d);
    const my: number = map.cellY(y + s * d);
    if (map.occupied(mx, my)) {
      return d;
    }
  }
  return maxRange;
}