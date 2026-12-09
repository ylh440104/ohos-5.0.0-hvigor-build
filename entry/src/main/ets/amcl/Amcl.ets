import { OccupancyMap } from './OccupancyMap';
import { DistanceField } from './DistanceField';
import { SensorModel } from './SensorModel';
import { MotionModel } from './MotionModel';
import { LaserScan, OdomDelta, Pose2D } from './Types';
import { Rng, wrapAngle } from './MathUtil';

export class Particle {
  x: number;
  y: number;
  th: number;
  w: number;

  constructor(x: number, y: number, th: number, w: number) {
    this.x = x;
    this.y = y;
    this.th = th;
    this.w = w;
  }
}

export class AmclConfig {
  numParticles: number;
  alphaSlow: number;
  alphaFast: number;
  roughening: number;

  constructor(numParticles: number) {
    this.numParticles = numParticles;
    this.alphaSlow = 0.001;
    this.alphaFast = 0.1;
    this.roughening = 0.02;
  }
}

export class Amcl {
  particles: Particle[];
  private map: OccupancyMap;
  private sensor: SensorModel;
  private motion: MotionModel;
  private rng: Rng;
  private cfg: AmclConfig;
  private freeCells: number[];
  private wSlow: number;
  private wFast: number;
  private neff: number;

  constructor(map: OccupancyMap, field: DistanceField, sensor: SensorModel,
    motion: MotionModel, rng: Rng, cfg: AmclConfig) {
    this.map = map;
    this.sensor = sensor;
    this.motion = motion;
    this.rng = rng;
    this.cfg = cfg;
    this.freeCells = map.freeCellList();
    this.wSlow = 0;
    this.wFast = 0;
    this.neff = 0;
    this.particles = [];
    for (let i: number = 0; i < cfg.numParticles; i++) {
      this.particles.push(new Particle(0, 0, 0, 1.0 / cfg.numParticles));
    }
  }

  initializeAt(pose: Pose2D, sx: number, sy: number, sth: number): void {
    const n: number = this.particles.length;
    for (let i: number = 0; i < n; i++) {
      const p: Particle = this.particles[i];
      p.x = pose.x + this.rng.nextGauss() * sx;
      p.y = pose.y + this.rng.nextGauss() * sy;
      p.th = wrapAngle(pose.th + this.rng.nextGauss() * sth);
      p.w = 1.0 / n;
    }
    this.wSlow = 0;
    this.wFast = 0;
  }

  initializeGlobal(): void {
    const n: number = this.particles.length;
    const total: number = this.freeCells.length;
    if (total === 0) {
      return;
    }
    for (let i: number = 0; i < n; i++) {
      const idx: number = this.freeCells[Math.floor(this.rng.next() * total)];
      const mx: number = idx % this.map.width;
      const my: number = Math.floor(idx / this.map.width);
      const p: Particle = this.particles[i];
      p.x = this.map.worldX(mx);
      p.y = this.map.worldY(my);
      p.th = wrapAngle(this.rng.next() * 2.0 * Math.PI - Math.PI);
      p.w = 1.0 / n;
    }
    this.wSlow = 0;
    this.wFast = 0;
  }

  predict(delta: OdomDelta): void {
    const n: number = this.particles.length;
    for (let i: number = 0; i < n; i++) {
      const p: Particle = this.particles[i];
      const s: OdomDelta = this.motion.sample(delta, this.rng);
      p.x += Math.cos(p.th) * s.dx - Math.sin(p.th) * s.dy;
      p.y += Math.sin(p.th) * s.dx + Math.cos(p.th) * s.dy;
      p.th = wrapAngle(p.th + s.dth);
    }
  }

  update(scan: LaserScan): number {
    const n: number = this.particles.length;
    let maxLog: number = -1e30;
    const logs: number[] = [];
    for (let i: number = 0; i < n; i++) {
      const p: Particle = this.particles[i];
      const lp: number = this.sensor.logLikelihood(new Pose2D(p.x, p.y, p.th), scan);
      logs.push(lp);
      if (lp > maxLog) {
        maxLog = lp;
      }
    }

    let sum: number = 0;
    for (let i: number = 0; i < n; i++) {
      const w: number = Math.exp(logs[i] - maxLog);
      this.particles[i].w = w;
      sum += w;
    }
    if (sum <= 0 || !isFinite(sum)) {
      for (let i: number = 0; i < n; i++) {
        this.particles[i].w = 1.0 / n;
      }
      sum = 1;
    }

    const wAvg: number = sum / n;

    let sumSq: number = 0;
    for (let i: number = 0; i < n; i++) {
      const w: number = this.particles[i].w / sum;
      this.particles[i].w = w;
      sumSq += w * w;
    }
    this.neff = sumSq > 0 ? 1.0 / sumSq : 0;

    if (this.wSlow === 0) {
      this.wSlow = wAvg;
      this.wFast = wAvg;
    } else {
      this.wSlow += this.cfg.alphaSlow * (wAvg - this.wSlow);
      this.wFast += this.cfg.alphaFast * (wAvg - this.wFast);
    }

    if (this.wFast < this.wSlow) {
      this.resample();
      this.wFast = wAvg;
    }
    return this.neff;
  }

  private resample(): void {
    const n: number = this.particles.length;
    const out: Particle[] = [];
    const step: number = 1.0 / n;
    let r: number = this.rng.next() * step;
    let c: number = this.particles[0].w;
    let i: number = 0;
    for (let m: number = 0; m < n; m++) {
      const u: number = r + m * step;
      while (u > c && i < n - 1) {
        i++;
        c += this.particles[i].w;
      }
      const src: Particle = this.particles[i];
      const np: Particle = new Particle(src.x, src.y, src.th, step);
      np.x += this.rng.nextGauss() * this.cfg.roughening;
      np.y += this.rng.nextGauss() * this.cfg.roughening;
      np.th = wrapAngle(np.th + this.rng.nextGauss() * this.cfg.roughening);
      out.push(np);
    }
    this.particles = out;
  }

  estimate(): Pose2D {
    const n: number = this.particles.length;
    let sx: number = 0;
    let sy: number = 0;
    let sc: number = 0;
    let ss: number = 0;
    for (let i: number = 0; i < n; i++) {
      const p: Particle = this.particles[i];
      sx += p.w * p.x;
      sy += p.w * p.y;
      sc += p.w * Math.cos(p.th);
      ss += p.w * Math.sin(p.th);
    }
    return new Pose2D(sx, sy, Math.atan2(ss, sc));
  }

  spread(): number {
    const est: Pose2D = this.estimate();
    const n: number = this.particles.length;
    let s: number = 0;
    for (let i: number = 0; i < n; i++) {
      const p: Particle = this.particles[i];
      const dx: number = p.x - est.x;
      const dy: number = p.y - est.y;
      s += p.w * (dx * dx + dy * dy);
    }
    return Math.sqrt(s);
  }
}