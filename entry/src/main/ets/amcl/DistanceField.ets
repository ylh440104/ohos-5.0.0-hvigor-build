import { OccupancyMap } from './OccupancyMap';

export class DistanceField {
  width: number;
  height: number;
  res: number;
  dist: number[];
  private map: OccupancyMap;

  constructor(map: OccupancyMap) {
    this.map = map;
    this.width = map.width;
    this.height = map.height;
    this.res = map.res;
    this.dist = [];
    const n: number = this.width * this.height;
    for (let i: number = 0; i < n; i++) {
      this.dist.push(1e9);
    }
    this.compute();
  }

  private compute(): void {
    const w: number = this.width;
    const h: number = this.height;
    const d: number[] = this.dist;
    const cells: number[] = this.map.cells;
    const n: number = w * h;

    for (let i: number = 0; i < n; i++) {
      if (cells[i] >= 50) {
        d[i] = 0;
      } else {
        d[i] = 1e9;
      }
    }

    const diag: number = 1.41421356;
    for (let y: number = 0; y < h; y++) {
      for (let x: number = 0; x < w; x++) {
        const i: number = y * w + x;
        let v: number = d[i];
        if (v === 0) {
          continue;
        }
        if (x > 0 && d[i - 1] + 1 < v) {
          v = d[i - 1] + 1;
        }
        if (y > 0) {
          if (d[i - w] + 1 < v) {
            v = d[i - w] + 1;
          }
          if (x > 0 && d[i - w - 1] + diag < v) {
            v = d[i - w - 1] + diag;
          }
          if (x < w - 1 && d[i - w + 1] + diag < v) {
            v = d[i - w + 1] + diag;
          }
        }
        d[i] = v;
      }
    }

    for (let y: number = h - 1; y >= 0; y--) {
      for (let x: number = w - 1; x >= 0; x--) {
        const i: number = y * w + x;
        let v: number = d[i];
        if (v === 0) {
          continue;
        }
        if (x < w - 1 && d[i + 1] + 1 < v) {
          v = d[i + 1] + 1;
        }
        if (y < h - 1) {
          if (d[i + w] + 1 < v) {
            v = d[i + w] + 1;
          }
          if (x < w - 1 && d[i + w + 1] + diag < v) {
            v = d[i + w + 1] + diag;
          }
          if (x > 0 && d[i + w - 1] + diag < v) {
            v = d[i + w - 1] + diag;
          }
        }
        d[i] = v;
      }
    }
  }

  distanceMeters(mx: number, my: number): number {
    if (mx < 0 || my < 0 || mx >= this.width || my >= this.height) {
      return 1.0;
    }
    const v: number = this.dist[my * this.width + mx];
    return v * this.res;
  }
}