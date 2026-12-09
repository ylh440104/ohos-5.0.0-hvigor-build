import { buildDemoMap } from './amcl/OccupancyMap';
import { DistanceField } from './amcl/DistanceField';
import { SensorModel } from './amcl/SensorModel';
import { BeamModel, BeamModelConfig } from './amcl/BeamModel';
import { MotionModel } from './amcl/MotionModel';
import { Amcl, AmclConfig } from './amcl/Amcl';
import { Simulator } from './amcl/Simulator';
import { Rng } from './amcl/MathUtil';
import { parseMap } from './amcl/MapLoader';
import { ISensorModel } from './amcl/ISensorModel';
import { Pose2D } from './amcl/Types';
import { parseScanMessage, parseOdomMessage, isScanMessage, OdomState } from './amcl/RosCodec';

function runFilter(sensor: ISensorModel, cfg: AmclConfig, steps: number, seed: number): number {
  const map = buildDemoMap();
  const field = new DistanceField(map);
  const rng = new Rng(seed);
  const motion = new MotionModel(0.06, 0.06, 0.08, 0.08);
  const amcl = new Amcl(map, sensor, motion, rng, cfg);
  const sim = new Simulator(map, rng, 120);
  sim.reset();
  amcl.initializeAt(sim.truePose, 0.35, 0.35, 0.12);
  for (let i = 0; i < steps; i++) {
    const step = sim.step(0.1);
    amcl.predict(step.delta);
    amcl.update(step.scan);
  }
  if (amcl.particleCount() < cfg.minParticles || amcl.particleCount() > cfg.maxParticles) {
    throw new Error('particle count out of range: ' + amcl.particleCount());
  }
  const est: Pose2D = amcl.estimate();
  const t: Pose2D = sim.truePose;
  const dx = est.x - t.x;
  const dy = est.y - t.y;
  return Math.sqrt(dx * dx + dy * dy);
}

function mapTest(): void {
  const pgm = 'P2\n4 3\n255\n0 254 254 254\n254 205 254 254\n254 254 254 0\n';
  const yaml = 'resolution: 0.1\norigin: [-2.0, -1.0, 0.0]\nnegate: 0\n';
  const map = parseMap(new Uint8Array(Buffer.from(pgm, 'ascii')), yaml);
  if (map.width !== 4 || map.height !== 3) {
    throw new Error('map size wrong');
  }
  if (map.cells[0] !== 100 || map.cells[11] !== 100) {
    throw new Error('occupied classification wrong');
  }
  if (map.cells[4] !== 0 || map.cells[5] !== -1) {
    throw new Error('free/unknown classification wrong');
  }
  console.log('map parse ok ' + map.width + 'x' + map.height + ' res ' + map.res);
}

declare const Buffer: {
  from(input: string, encoding: string): Uint8Array;
};

function rosTest(): void {
  const scanJson = '{"op":"publish","topic":"/scan","msg":{"angle_min":-1.0,'
    + '"angle_increment":1.0,"range_min":0.1,"range_max":10.0,"ranges":[1.0,2.0]}}';
  if (!isScanMessage(scanJson)) {
    throw new Error('scan message not recognized');
  }
  const scan = parseScanMessage(scanJson);
  if (scan === null) {
    throw new Error('scan parse failed');
  }
  if (scan.angles.length !== 2 || Math.abs(scan.angles[1]) > 1e-9) {
    throw new Error('scan angles wrong');
  }
  if (scan.ranges[1] !== 2.0 || scan.maxRange !== 10.0) {
    throw new Error('scan body wrong');
  }
  const odom1 = '{"op":"publish","topic":"/odom","msg":{"pose":{"pose":{'
    + '"position":{"x":1.0,"y":2.0,"z":0.0},'
    + '"orientation":{"x":0.0,"y":0.0,"z":0.0,"w":1.0}}}}}';
  const odom2 = '{"op":"publish","topic":"/odom","msg":{"pose":{"pose":{'
    + '"position":{"x":1.0,"y":3.0,"z":0.0},'
    + '"orientation":{"x":0.0,"y":0.0,"z":0.70710678,"w":0.70710678}}}}}';
  const st = new OdomState();
  if (parseOdomMessage(odom1, st) !== null) {
    throw new Error('first odom should only initialize state');
  }
  const d = parseOdomMessage(odom2, st);
  if (d === null) {
    throw new Error('second odom parse failed');
  }
  if (Math.abs(d.dx) > 1e-6 || Math.abs(d.dy - 1.0) > 1e-6) {
    throw new Error('odom delta wrong: ' + d.dx.toFixed(3) + ',' + d.dy.toFixed(3));
  }
  if (Math.abs(d.dth - Math.PI * 0.5) > 1e-3) {
    throw new Error('odom yaw wrong');
  }
  console.log('ros codec ok');
}

mapTest();
rosTest();

const map = buildDemoMap();
const field = new DistanceField(map);

const cfgLikelihood = new AmclConfig();
cfgLikelihood.minParticles = 200;
cfgLikelihood.maxParticles = 2000;
const errField = runFilter(new SensorModel(map, field, 0.22, 0.05), cfgLikelihood, 250, 424242);
console.log('likelihood field error: ' + errField.toFixed(4) + ' m');

const beamCfg = new BeamModelConfig();
beamCfg.beamStep = 4;
const cfgBeam = new AmclConfig();
cfgBeam.minParticles = 120;
cfgBeam.maxParticles = 400;
cfgBeam.kldEnabled = true;
const errBeam = runFilter(new BeamModel(map, beamCfg), cfgBeam, 120, 777001);
console.log('beam model error: ' + errBeam.toFixed(4) + ' m');

if (errField > 0.6) {
  throw new Error('likelihood field selftest failed');
}
if (errBeam > 1.0) {
  throw new Error('beam model selftest failed');
}
console.log('SELFTEST OK');