import webSocket from '@ohos.net.webSocket';
import { BusinessError } from '@ohos.base';
import { LaserScan, OdomDelta } from './Types';
import { OdomState, parseScanMessage, parseOdomMessage, isScanMessage, isOdomMessage } from './RosCodec';

export class RosBridge {
  onScan: ((scan: LaserScan) => void) | null = null;
  onOdom: ((dx: number, dy: number, dth: number) => void) | null = null;
  onState: ((state: string) => void) | null = null;
  private ws: webSocket.WebSocket | null = null;
  private state: OdomState = new OdomState();

  private emit(text: string): void {
    if (this.onState !== null) {
      this.onState(text);
    }
  }

  connect(url: string): void {
    this.close();
    const ws: webSocket.WebSocket = webSocket.createWebSocket();
    this.ws = ws;
    this.state = new OdomState();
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
    this.state = new OdomState();
  }

  private handle(text: string): void {
    if (isScanMessage(text)) {
      const scan: LaserScan | null = parseScanMessage(text);
      if (scan !== null && this.onScan !== null) {
        this.onScan(scan);
      }
      return;
    }
    if (isOdomMessage(text)) {
      const delta: OdomDelta | null = parseOdomMessage(text, this.state);
      if (delta !== null && this.onOdom !== null) {
        this.onOdom(delta.dx, delta.dy, delta.dth);
      }
    }
  }
}