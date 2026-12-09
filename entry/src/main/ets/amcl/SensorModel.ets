import { OccupancyMap } from './OccupancyMap';
import { DistanceField } from './DistanceField';
import { LaserScan, Pose2D } from './Types';
import { ISensorModel } from './ISensorModel';

export class SensorModel implements ISensorModel {
  private map: OccupancyMap;
  private field: DistanceField;
  private sigma: number;
  private sigmaSq2: number;
  private zRand: number;

  constructor(map: OccupancyMap, field: DistanceField, sigma: number, zRand: number) {
    this.map = map;
    this.field = field;
    this.sigma = sigma;
    this.sigmaSq2 = 2.0 * sigma * sigma;
    this.zRand = zRand;
  }

  logLikelihood(pose: Pose2D, scan: LaserScan): number {
    let sum: number = 0;
    let used: number = 0;
    const n: number = scan.ranges.length;
    for (let i: number = 0; i < n; i++) {
      const r: number = scan.ranges[i];
      if (r >= scan.maxRange * 0.995 || r <= scan.rangeMin) {
        continue;
      }
      const a: number = pose.th + scan.angles[i];
      const wx: number = pose.x + Math.cos(a) * r;
      const wy: number = pose.y + Math.sin(a) * r;
      const mx: number = this.map.cellX(wx);
      const my: number = this.map.cellY(wy);
      const d: number = this.field.distanceMeters(mx, my);
      const pHit: number = Math.exp(-(d * d) / this.sigmaSq2);
      let p: number = pHit + this.zRand;
      if (p < 1e-6) {
        p = 1e-6;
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