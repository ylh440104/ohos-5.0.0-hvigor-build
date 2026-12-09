export class OccupancyMap {
  width: number;
  height: number;
  res: number;
  ox: number;
  oy: number;
  cells: number[];

  constructor(width: number, height: number, res: number, ox: number, oy: number) {
    this.width = width;
    this.height = height;
    this.res = res;
    this.ox = ox;
    this.oy = oy;
    const n: number = width * height;
    this.cells = [];
    for (let i: number = 0; i < n; i++) {
      this.cells.push(0);
    }
  }

  idx(mx: number, my: number): number {
    return my * this.width + mx;
  }

  inside(mx: number, my: number): boolean {
    return mx >= 0 && my >= 0 && mx < this.width && my < this.height;
  }

  occupied(mx: number, my: number): boolean {
    if (!this.inside(mx, my)) {
      return true;
    }
    return this.cells[this.idx(mx, my)] >= 50;
  }

  freeByIndex(i: number): boolean {
    return this.cells[i] < 50 && this.cells[i] >= 0;
  }

  cellX(wx: number): number {
    return Math.floor((wx - this.ox) / this.res);
  }

  cellY(wy: number): number {
    return Math.floor((wy - this.oy) / this.res);
  }

  worldX(mx: number): number {
    return this.ox + (mx + 0.5) * this.res;
  }

  worldY(my: number): number {
    return this.oy + (my + 0.5) * this.res;
  }

  setOccupied(mx: number, my: number, v: number): void {
    if (this.inside(mx, my)) {
      this.cells[this.idx(mx, my)] = v;
    }
  }

  fillRect(x0: number, y0: number, x1: number, y1: number, v: number): void {
    for (let y: number = y0; y <= y1; y++) {
      for (let x: number = x0; x <= x1; x++) {
        this.setOccupied(x, y, v);
      }
    }
  }

  freeCellList(): number[] {
    const out: number[] = [];
    const n: number = this.width * this.height;
    for (let i: number = 0; i < n; i++) {
      if (this.cells[i] === 0) {
        out.push(i);
      }
    }
    return out;
  }
}

export function buildDemoMap(): OccupancyMap {
  const res: number = 0.05;
  const width: number = 320;
  const height: number = 320;
  const map: OccupancyMap = new OccupancyMap(width, height, res, 0, 0);
  for (let y: number = 0; y < height; y++) {
    for (let x: number = 0; x < width; x++) {
      if (x < 3 || y < 3 || x >= width - 3 || y >= height - 3) {
        map.setOccupied(x, y, 100);
      }
    }
  }
  map.fillRect(60, 60, 66, 220, 100);
  map.fillRect(60, 214, 220, 220, 100);
  map.fillRect(200, 40, 206, 160, 100);
  map.fillRect(120, 120, 180, 126, 100);
  map.fillRect(120, 170, 126, 210, 100);
  map.fillRect(240, 240, 300, 246, 100);
  map.fillRect(40, 280, 46, 316, 100);
  return map;
}