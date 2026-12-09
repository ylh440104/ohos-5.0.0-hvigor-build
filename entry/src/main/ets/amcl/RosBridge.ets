import webSocket from '@ohos.net.webSocket';
import { BusinessError } from '@ohos.base';
import { LaserScan } from './Types';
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

export class RosBridge {
  onScan: ((scan: LaserScan) => void) | null = null;
  onOdom: ((dx: number, dy: number, dth: number) => void) | null = null;
  onState: ((state: string) => void) | null = null;
  private ws: webSocket.WebSocket | null = null;
  private lastYaw: number = 0;
  private lastX: number = 0;
  private lastY: number = 0;
  private hasLast: boolean = false;

  private emit(text: string): void {
    if (this.onState !== null) {
      this.onState(text);
    }
  }

  connect(url: string): void {
    this.close();
    const ws: webSocket.WebSocket = webSocket.createWebSocket();
    this.ws = ws;
    this.hasLast = false;
    ws.on('open', (err: BusinessError, value: Object) => {
      this.emit('ws open');
      ws.send('{"op":"subscribe","topic":"/scan"}', (e: BusinessError, ok: boolean) => {
      });
      ws.send('{"op":"subscribe","topic":"/odom"}', (e: BusinessError, ok: boolean) => {
      });
    });
    ws.on('message', (err: BusinessError, value: string | ArrayBuffer) => {
      if (typeof value === 'string') {
        this.handle(value);
      }
    });
    ws.on('close', (err: BusinessError, value: Object) => {
      this.emit('ws closed');
    });
    ws.on('error', (err: BusinessError) => {
      this.emit('ws error');
    });
    ws.connect(url, (err: BusinessError, ok: boolean) => {
      if (err) {
        this.emit('connect failed');
      }
    });
  }

  close(): void {
    if (this.ws !== null) {
      this.ws.close((err: BusinessError, ok: boolean) => {
      });
      this.ws = null;
    }
    this.hasLast = false;
  }

  private handle(text: string): void {
    if (text.indexOf('/scan') >= 0) {
      this.handleScan(text);
    } else if (text.indexOf('/odom') >= 0) {
      this.handleOdom(text);
    }
  }

  private handleScan(text: string): void {
    const w: RosMessage = JSON.parse(text) as RosMessage;
    const b: ScanBody = w.msg as ScanBody;
    const ranges: number[] = b.ranges;
    if (ranges.length === 0) {
      return;
    }
    const angles: number[] = [];
    let a: number = b.angle_min;
    for (let i: number = 0; i < ranges.length; i++) {
      angles.push(a);
      a += b.angle_increment;
    }
    const scan: LaserScan = new LaserScan(angles, ranges, b.range_max, b.range_min);
    if (this.onScan !== null) {
      this.onScan(scan);
    }
  }

  private handleOdom(text: string): void {
    const w: RosMessage = JSON.parse(text) as RosMessage;
    const b: OdomBody = w.msg as OdomBody;
    const p: PoseBody = b.pose.pose;
    const q: QuatMsg = p.orientation;
    const yaw: number = Math.atan2(2.0 * (q.w * q.z + q.x * q.y),
      1.0 - 2.0 * (q.y * q.y + q.z * q.z));
    if (!this.hasLast) {
      this.lastX = p.position.x;
      this.lastY = p.position.y;
      this.lastYaw = yaw;
      this.hasLast = true;
      return;
    }
    const wdx: number = p.position.x - this.lastX;
    const wdy: number = p.position.y - this.lastY;
    const c: number = Math.cos(-this.lastYaw);
    const s: number = Math.sin(-this.lastYaw);
    const dx: number = c * wdx - s * wdy;
    const dy: number = s * wdx + c * wdy;
    const dth: number = wrapAngle(yaw - this.lastYaw);
    this.lastX = p.position.x;
    this.lastY = p.position.y;
    this.lastYaw = yaw;
    if (this.onOdom !== null) {
      this.onOdom(dx, dy, dth);
    }
  }
}