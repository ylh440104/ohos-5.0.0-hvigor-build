import { OccupancyMap } from './OccupancyMap';
import { LaserScan, OdomDelta, Pose2D } from './Types';
import { Rng, wrapAngle } from './MathUtil';

export class SimStep {
  delta: OdomDelta;
  scan: LaserScan;
  truth: Pose2D;

  constructor(delta: OdomDelta, scan: LaserScan, truth: Pose2D) {
    this.delta = delta;
    this.scan = scan;
    this.truth = truth;
  }
}

export class Simulator {
  map: OccupancyMap;
  truePose: Pose2D;
  private rng: Rng;
  private cx: number;
  private cy: number;
  private radius: number;
  private arc: number;
  private speed: number;
  private angles: number[];
  private maxRange: number;
  private rangeMin: number;
  private prevX: number;
  private prevY: number;
  private prevTh: number;

  constructor(map: OccupancyMap, rng: Rng, numBeams: number) {
    this.map = map;
    this.rng = rng;
    this.cx = map.ox + map.width * map.res * 0.5;
    this.cy = map.oy + map.height * map.res * 0.5;
    const half: number = Math.min(map.width, map.height) * map.res * 0.5;
    this.radius = Math.min(4.2, half * 0.6);
    this.arc = 0.0;
    this.speed = 0.7;
    this.maxRange = 8.0;
    this.rangeMin = 0.12;
    this.angles = [];
    for (let i: number = 0; i < numBeams; i++) {
      this.angles.push(-Math.PI + (2.0 * Math.PI * i) / numBeams);
    }
    this.truePose = new Pose2D(this.cx + this.radius, this.cy, Math.PI * 0.5);
    this.prevX = this.truePose.x;
    this.prevY = this.truePose.y;
    this.prevTh = this.truePose.th;
  }

  reset(): void {
    this.arc = 0.0;
    this.truePose = new Pose2D(this.cx + this.radius, this.cy, Math.PI * 0.5);
    this.prevX = this.truePose.x;
    this.prevY = this.truePose.y;
    this.prevTh = this.truePose.th;
  }

  raycast(x: number, y: number, th: number, maxRange: number): number {
    const step: number = 0.03;
    const c: number = Math.cos(th);
    const s: number = Math.sin(th);
    let d: number = 0.0;
    while (d < maxRange) {
      d += step;
      const mx: number = this.map.cellX(x + c * d);
      const my: number = this.map.cellY(y + s * d);
      if (this.map.occupied(mx, my)) {
        return d;
      }
    }
    return maxRange;
  }

  step(dt: number): SimStep {
    const omega: number = this.speed / this.radius;
    this.arc = this.arc + omega * dt;
    const nx: number = this.cx + this.radius * Math.cos(this.arc);
    const ny: number = this.cy + this.radius * Math.sin(this.arc);
    const nth: number = wrapAngle(this.arc + Math.PI * 0.5);

    const wdx: number = nx - this.prevX;
    const wdy: number = ny - this.prevY;
    const c: number = Math.cos(-this.prevTh);
    const s: number = Math.sin(-this.prevTh);
    const dx: number = c * wdx - s * wdy;
    const dy: number = s * wdx + c * wdy;
    const dth: number = wrapAngle(nth - this.prevTh);

    const n: number = 0.01 + 0.08 * Math.abs(dx) + 0.08 * Math.abs(dy);
    const nt: number = 0.005 + 0.1 * Math.abs(dth);
    const mdx: number = dx + this.rng.nextGauss() * n;
    const mdy: number = dy + this.rng.nextGauss() * n;
    const mdth: number = dth + this.rng.nextGauss() * nt;

    this.prevX = nx;
    this.prevY = ny;
    this.prevTh = nth;
    this.truePose = new Pose2D(nx, ny, nth);

    const ranges: number[] = [];
    const cnt: number = this.angles.length;
    for (let i: number = 0; i < cnt; i++) {
      const a: number = nth + this.angles[i];
      let r: number = this.raycast(nx, ny, a, this.maxRange);
      if (r < this.maxRange) {
        r += this.rng.nextGauss() * 0.02;
        if (r < this.rangeMin) {
          r = this.rangeMin;
        }
      }
      if (this.rng.next() < 0.03) {
        r = this.maxRange;
      }
      ranges.push(r);
    }
    const scan: LaserScan = new LaserScan(this.angles, ranges, this.maxRange, this.rangeMin);
    return new SimStep(new OdomDelta(mdx, mdy, mdth), scan, this.truePose);
  }
}