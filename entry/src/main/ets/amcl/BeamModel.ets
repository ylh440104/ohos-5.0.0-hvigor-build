import { OccupancyMap } from './OccupancyMap';
import { LaserScan, Pose2D } from './Types';
import { ISensorModel } from './ISensorModel';
import { raycast } from './RayCaster';

export class BeamModelConfig {
  zHit: number = 0.7;
  zShort: number = 0.1;
  zMax: number = 0.1;
  zRand: number = 0.1;
  sigmaHit: number = 0.12;
  lambdaShort: number = 0.2;
  beamStep: number = 4;
  stepSize: number = 0.04;
}

export class BeamModel implements ISensorModel {
  private map: OccupancyMap;
  private cfg: BeamModelConfig;
  private normalizer: number;

  constructor(map: OccupancyMap, cfg: BeamModelConfig) {
    this.map = map;
    this.cfg = cfg;
    this.normalizer = 1.0 / (cfg.sigmaHit * Math.sqrt(2.0 * Math.PI));
  }

  logLikelihood(pose: Pose2D, scan: LaserScan): number {
    const n: number = scan.ranges.length;
    const step: number = Math.max(1, Math.floor(this.cfg.beamStep));
    let sum: number = 0;
    let used: number = 0;
    for (let i: number = 0; i < n; i += step) {
      const r: number = scan.ranges[i];
      if (r <= scan.rangeMin) {
        continue;
      }
      const a: number = pose.th + scan.angles[i];
      const expected: number = raycast(this.map, pose.x, pose.y, a, scan.maxRange, this.cfg.stepSize);
      let p: number = 0;
      const diff: number = r - expected;
      p += this.cfg.zHit * this.normalizer * Math.exp(-(diff * diff) / (2.0 * this.cfg.sigmaHit * this.cfg.sigmaHit));
      if (r < expected) {
        p += this.cfg.zShort * this.cfg.lambdaShort * Math.exp(-this.cfg.lambdaShort * r);
      }
      if (r >= scan.maxRange * 0.995) {
        p += this.cfg.zMax;
      }
      p += this.cfg.zRand / scan.maxRange;
      if (p < 1e-9) {
        p = 1e-9;
      }
      sum += Math.log(p);
      used++;
    }
    if (used === 0) {
      return 0;
    }
    return sum / used;
  }
}