import { OccupancyMap, buildDemoMap } from './OccupancyMap';
import { DistanceField } from './DistanceField';
import { SensorModel } from './SensorModel';
import { BeamModel, BeamModelConfig } from './BeamModel';
import { ISensorModel } from './ISensorModel';
import { MotionModel } from './MotionModel';
import { Amcl, AmclConfig } from './Amcl';
import { Simulator } from './Simulator';
import { parseMap } from './MapLoader';
import { Rng } from './MathUtil';
import { Pose2D } from './Types';

export class AmclCore {
  map: OccupancyMap;
  field: DistanceField;
  sensor: ISensorModel;
  motion: MotionModel;
  rng: Rng;
  amcl: Amcl;
  sim: Simulator;
  useBeam: boolean;
  mapName: string;
  initError: string;

  constructor(pgm: Uint8Array | null, yaml: string) {
    this.initError = '';
    let loaded: OccupancyMap | null = null;
    if (pgm !== null && yaml.length > 0) {
      try {
        loaded = parseMap(pgm, yaml);
      } catch (e) {
        this.initError = 'map parse failed, using demo map';
        loaded = null;
      }
    }
    if (loaded !== null) {
      this.map = loaded;
      this.mapName = 'rawfile';
    } else {
      this.map = buildDemoMap();
      this.mapName = 'demo';
    }
    this.field = new DistanceField(this.map);
    this.rng = new Rng(20241209);
    this.useBeam = false;
    this.sensor = new SensorModel(this.map, this.field, 0.22, 0.05);
    this.motion = new MotionModel(0.06, 0.06, 0.08, 0.08);
    this.amcl = new Amcl(this.map, this.sensor, this.motion, this.rng, this.buildConfig());
    this.sim = new Simulator(this.map, this.rng, 120);
    this.resetLocal();
  }

  private buildConfig(): AmclConfig {
    const cfg: AmclConfig = new AmclConfig();
    cfg.minParticles = 200;
    cfg.maxParticles = 2000;
    cfg.kldEnabled = true;
    cfg.recoveryEnabled = true;
    return cfg;
  }

  setBeamModel(on: boolean): void {
    if (this.useBeam === on) {
      return;
    }
    this.useBeam = on;
    if (on) {
      const bc: BeamModelConfig = new BeamModelConfig();
      this.sensor = new BeamModel(this.map, bc);
    } else {
      this.sensor = new SensorModel(this.map, this.field, 0.22, 0.05);
    }
    this.amcl = new Amcl(this.map, this.sensor, this.motion, this.rng, this.buildConfig());
    this.resetLocal();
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