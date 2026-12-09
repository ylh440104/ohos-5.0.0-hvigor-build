import { buildDemoMap } from './amcl/OccupancyMap';
import { DistanceField } from './amcl/DistanceField';
import { SensorModel } from './amcl/SensorModel';
import { MotionModel } from './amcl/MotionModel';
import { Amcl, AmclConfig } from './amcl/Amcl';
import { Simulator } from './amcl/Simulator';
import { Rng } from './amcl/MathUtil';
import { Pose2D } from './amcl/Types';

function run(steps: number): number {
  const map = buildDemoMap();
  const field = new DistanceField(map);
  const rng = new Rng(424242);
  const sensor = new SensorModel(map, field, 0.22, 0.05);
  const motion = new MotionModel(0.06, 0.06, 0.08, 0.08);
  const amcl = new Amcl(map, field, sensor, motion, rng, new AmclConfig(300));
  const sim = new Simulator(map, rng, 120);

  sim.reset();
  amcl.initializeAt(sim.truePose, 0.35, 0.35, 0.12);

  for (let i = 0; i < steps; i++) {
    const step = sim.step(0.1);
    amcl.predict(step.delta);
    amcl.update(step.scan);
  }

  const est: Pose2D = amcl.estimate();
  const t: Pose2D = sim.truePose;
  const dx = est.x - t.x;
  const dy = est.y - t.y;
  return Math.sqrt(dx * dx + dy * dy);
}

const err = run(250);
console.log('final position error: ' + err.toFixed(4) + ' m');
if (err > 0.6) {
  throw new Error('SELFTEST FAILED');
}
console.log('SELFTEST OK');