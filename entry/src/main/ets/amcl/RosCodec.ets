import { LaserScan, OdomDelta } from './Types';
import { wrapAngle } from './MathUtil';

class Vec3Msg {
  x: number = 0;
  y: number = 0;
  z: number = 0;
}

class QuatMsg {
  x: number = 0;
  y: number = 0;
  z: number = 0;
  w: number = 1;
}

class PoseBody {
  position: Vec3Msg = new Vec3Msg();
  orientation: QuatMsg = new QuatMsg();
}

class PoseCovBody {
  pose: PoseBody = new PoseBody();
}

class OdomBody {
  pose: PoseCovBody = new PoseCovBody();
}

class ScanBody {
  angle_min: number = 0;
  angle_increment: number = 0;
  range_min: number = 0;
  range_max: number = 0;
  ranges: number[] = [];
}

class RosMessage {
  op: string = '';
  topic: string = '';
  msg: Object = new Object();
}

export class OdomState {
  x: number = 0;
  y: number = 0;
  yaw: number = 0;
  has: boolean = false;
}

export function isScanMessage(text: string): boolean {
  return text.indexOf('/scan') >= 0 && text.indexOf('"msg"') >= 0;
}

export function isOdomMessage(text: string): boolean {
  return text.indexOf('/odom') >= 0 && text.indexOf('"msg"') >= 0;
}

export function parseScanMessage(text: string): LaserScan | null {
  try {
    const w: RosMessage = JSON.parse(text) as RosMessage;
    const b: ScanBody = w.msg as ScanBody;
    if (b === null || b.ranges === null || b.ranges.length === 0) {
      return null;
    }
    const angles: number[] = [];
    let a: number = b.angle_min;
    for (let i: number = 0; i < b.ranges.length; i++) {
      angles.push(a);
      a += b.angle_increment;
    }
    return new LaserScan(angles, b.ranges, b.range_max, b.range_min);
  } catch (e) {
    return null;
  }
}

export function parseOdomMessage(text: string, state: OdomState): OdomDelta | null {
  try {
    const w: RosMessage = JSON.parse(text) as RosMessage;
    const b: OdomBody = w.msg as OdomBody;
    const p: PoseBody = b.pose.pose;
    const q: QuatMsg = p.orientation;
    const yaw: number = Math.atan2(2.0 * (q.w * q.z + q.x * q.y),
      1.0 - 2.0 * (q.y * q.y + q.z * q.z));
    if (!state.has) {
      state.x = p.position.x;
      state.y = p.position.y;
      state.yaw = yaw;
      state.has = true;
      return null;
    }
    const wdx: number = p.position.x - state.x;
    const wdy: number = p.position.y - state.y;
    const c: number = Math.cos(-state.yaw);
    const s: number = Math.sin(-state.yaw);
    const dx: number = c * wdx - s * wdy;
    const dy: number = s * wdx + c * wdy;
    const dth: number = wrapAngle(yaw - state.yaw);
    state.x = p.position.x;
    state.y = p.position.y;
    state.yaw = yaw;
    return new OdomDelta(dx, dy, dth);
  } catch (e) {
    return null;
  }
}