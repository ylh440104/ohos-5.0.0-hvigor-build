import { OccupancyMap, buildDemoMap } from './OccupancyMap';
import { DistanceField } from './DistanceField';
import { SensorModel } from './SensorModel';
import { MotionModel } from './MotionModel';
import { Amcl, AmclConfig } from './Amcl';
import { Simulator } from './Simulator';
import { Rng } from './MathUtil';
import { Pose2D } from './Types';

export class AppState {
  map: OccupancyMap;
  field: DistanceField;
  sensor: SensorModel;
  motion: MotionModel;
  rng: Rng;
  amcl: Amcl;
  sim: Simulator;

  constructor() {
    this.map = buildDemoMap();
    this.field = new DistanceField(this.map);
    this.rng = new Rng(20241209);
    this.sensor = new SensorModel(this.map, this.field, 0.22, 0.05);
    this.motion = new MotionModel(0.06, 0.06, 0.08, 0.08);
    this.amcl = new Amcl(this.map, this.field, this.sensor, this.motion,
      this.rng, new AmclConfig(300));
    this.sim = new Simulator(this.map, this.rng, 120);
  }

  resetLocal(): void {
    this.sim.reset();
    const t: Pose2D = this.sim.truePose;
    this.amcl.initializeAt(t, 0.35, 0.35, 0.12);
  }

  resetGlobal(): void {
    this.sim.reset();
    this.amcl.initializeGlobal();
  }
}