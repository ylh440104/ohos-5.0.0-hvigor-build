import { OccupancyMap } from './OccupancyMap';
import { ISensorModel } from './ISensorModel';
import { MotionModel } from './MotionModel';
import { KldSampler } from './KldSampler';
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
  minParticles: number = 200;
  maxParticles: number = 2000;
  kldEnabled: boolean = true;
  kldEpsilon: number = 0.05;
  kldZ: number = 2.326;
  kldBinSize: number = 0.5;
  recoveryEnabled: boolean = true;
  recoveryFactor: number = 0.5;
  alphaSlow: number = 0.001;
  alphaFast: number = 0.1;
  roughening: number = 0.02;
}

export class Amcl {
  particles: Particle[];
  private map: OccupancyMap;
  private sensor: ISensorModel;
  private motion: MotionModel;
  private rng: Rng;
  private cfg: AmclConfig;
  private kld: KldSampler;
  private freeCells: number[];
  private wSlow: number;
  private wFast: number;
  private neff: number;
  private lastResampled: number;

  constructor(map: OccupancyMap, sensor: ISensorModel, motion: MotionModel,
    rng: Rng, cfg: AmclConfig) {
    this.map = map;
    this.sensor = sensor;
    this.motion = motion;
    this.rng = rng;
    this.cfg = cfg;
    this.kld = new KldSampler(cfg.kldBinSize);
    this.freeCells = map.freeCellList();
    this.wSlow = 0;
    this.wFast = 0;
    this.neff = 0;
    this.lastResampled = cfg.minParticles;
    this.particles = [];
    for (let i: number = 0; i < cfg.minParticles; i++) {
      this.particles.push(new Particle(0, 0, 0, 1.0 / cfg.minParticles));
    }
  }

  particleCount(): number {
    return this.particles.length;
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
    for (let i: number = 0; i < n; i++) {
      const p: Particle = this.particles[i];
      this.sampleFree(p);
      p.w = 1.0 / n;
    }
    this.wSlow = 0;
    this.wFast = 0;
  }

  private sampleFree(p: Particle): void {
    const total: number = this.freeCells.length;
    if (total === 0) {
      p.x = 0;
      p.y = 0;
      p.th = 0;
      return;
    }
    const idx: number = this.freeCells[Math.floor(this.rng.next() * total)];
    const mx: number = idx % this.map.width;
    const my: number = Math.floor(idx / this.map.width);
    p.x = this.map.worldX(mx);
    p.y = this.map.worldY(my);
    p.th = wrapAngle(this.rng.next() * 2.0 * Math.PI - Math.PI);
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
      sum = n;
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
      const ratio: number = this.wSlow > 0 ? 1.0 - this.wFast / this.wSlow : 0;
      this.resample();
      if (this.cfg.recoveryEnabled && ratio > 0) {
        this.injectRandom(ratio);
      }
      this.wFast = wAvg;
    }
    return this.neff;
  }

  private injectRandom(ratio: number): void {
    const n: number = this.particles.length;
    let frac: number = ratio * this.cfg.recoveryFactor;
    if (frac > 0.5) {
      frac = 0.5;
    }
    const count: number = Math.floor(n * frac);
    for (let i: number = 0; i < count; i++) {
      const idx: number = Math.floor(this.rng.next() * n);
      this.sampleFree(this.particles[idx]);
      this.particles[idx].w = 1.0 / n;
    }
  }

  private resample(): void {
    const n: number = this.particles.length;
    const out: Particle[] = [];
    const step: number = 1.0 / n;
    let r: number = this.rng.next() * step;
    let c: number = this.particles[0].w;
    let i: number = 0;
    this.kld.reset();

    const maxN: number = this.cfg.maxParticles;
    const minN: number = this.cfg.minParticles;

    for (let m: number = 0; m < maxN; m++) {
      if (m > 0 && out.length >= minN) {
        const required: number = this.cfg.kldEnabled ?
          this.kld.requiredSamples(this.cfg.kldEpsilon, this.cfg.kldZ) : 0;
        if (!this.cfg.kldEnabled || (required > 0 && out.length >= required)) {
          break;
        }
      }
      const u: number = r + m * step;
      while (u > c && i < n - 1) {
        i++;
        c += this.particles[i].w;
      }
      const src: Particle = this.particles[i];
      const np: Particle = new Particle(src.x, src.y, src.th, 1.0 / n);
      np.x += this.rng.nextGauss() * this.cfg.roughening;
      np.y += this.rng.nextGauss() * this.cfg.roughening;
      np.th = wrapAngle(np.th + this.rng.nextGauss() * this.cfg.roughening);
      out.push(np);
      this.kld.add(np.x, np.y);
    }

    while (out.length < minN) {
      const src: Particle = out[Math.floor(this.rng.next() * out.length)];
      out.push(new Particle(src.x + this.rng.nextGauss() * this.cfg.roughening,
        src.y + this.rng.nextGauss() * this.cfg.roughening,
        wrapAngle(src.th + this.rng.nextGauss() * this.cfg.roughening),
        1.0 / out.length));
    }

    const w: number = 1.0 / out.length;
    for (let k: number = 0; k < out.length; k++) {
      out[k].w = w;
    }
    this.particles = out;
    this.lastResampled = out.length;
  }

  resampledCount(): number {
    return this.lastResampled;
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