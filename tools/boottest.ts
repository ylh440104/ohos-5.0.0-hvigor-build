import { AmclCore } from './amcl/AmclCore';
import { Pose2D } from './amcl/Types';

declare const require: (name: string) => {
  readFileSync(path: string): Uint8Array;
};

const fs = require('fs');

function bytesToString(b: Uint8Array): string {
  let s = '';
  for (let i = 0; i < b.length; i++) {
    s += String.fromCharCode(b[i]);
  }
  return s;
}

const pgm = fs.readFileSync('entry/src/main/resources/rawfile/map.pgm');
const yaml = bytesToString(fs.readFileSync('entry/src/main/resources/rawfile/map.yaml'));

const core = new AmclCore(pgm, yaml);
if (core.mapName !== 'rawfile') {
  throw new Error('map not loaded from rawfile: ' + core.mapName);
}
if (core.map.width !== 240 || core.map.height !== 240) {
  throw new Error('unexpected map size ' + core.map.width + 'x' + core.map.height);
}
if (core.initError.length !== 0) {
  throw new Error('init error: ' + core.initError);
}

const est0: Pose2D = core.amcl.estimate();
if (!isFinite(est0.x) || !isFinite(est0.y) || !isFinite(est0.th)) {
  throw new Error('non finite initial estimate');
}

for (let i = 0; i < 5; i++) {
  const step = core.sim.step(0.1);
  core.amcl.predict(step.delta);
  core.amcl.update(step.scan);
}

core.setBeamModel(true);
const step = core.sim.step(0.1);
core.amcl.predict(step.delta);
core.amcl.update(step.scan);

const est: Pose2D = core.amcl.estimate();
if (!isFinite(est.x) || !isFinite(est.y) || !isFinite(est.th)) {
  throw new Error('non finite estimate after steps');
}
if (core.amcl.particleCount() <= 0) {
  throw new Error('no particles');
}

core.resetGlobal();
core.resetLocal();

console.log('map ' + core.mapName + ' ' + core.map.width + 'x' + core.map.height
  + ' particles ' + core.amcl.particleCount());
console.log('BOOTTEST OK');