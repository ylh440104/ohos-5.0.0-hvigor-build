import { AppState } from '../amcl/AppState';
import { Pose2D, LaserScan, OdomDelta } from '../amcl/Types';
import { SimStep } from '../amcl/Simulator';
import { Particle } from '../amcl/Amcl';

@Entry
@Component
struct Index {
  private app: AppState = new AppState(null, '');
  private bgSettings: RenderingContextSettings = new RenderingContextSettings(true);
  private fgSettings: RenderingContextSettings = new RenderingContextSettings(true);
  private bgCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.bgSettings);
  private fgCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.fgSettings);
  private timer: number = -1;
  private running: boolean = false;
  private mapReady: boolean = false;
  private fgReady: boolean = false;
  private lastEst: Pose2D = new Pose2D(0, 0, 0);
  private lastTruth: Pose2D = new Pose2D(0, 0, 0);
  private rosMode: boolean = false;
  private pendingDx: number = 0;
  private pendingDy: number = 0;
  private pendingDth: number = 0;

  @State status: string = 'ready';
  @State rosState: string = 'ros idle';
  @State buttonLabel: string = 'Start';
  @State url: string = 'ws://192.168.1.10:9090';
  @State beamOn: boolean = false;
  @State mapInfo: string = '';

  aboutToAppear(): void {
    let pgm: Uint8Array | null = null;
    let yaml: string = '';
    try {
      const rm = getContext(this).resourceManager;
      pgm = rm.getRawFileContentSync('map.pgm');
      const yb: Uint8Array = rm.getRawFileContentSync('map.yaml');
      yaml = this.bytesToStr(yb);
    } catch (e) {
      pgm = null;
      yaml = '';
    }
    this.app = new AppState(pgm, yaml);
    this.mapInfo = this.app.mapName + ' ' + this.app.map.width + 'x' + this.app.map.height;
    this.wireRos();
    this.app.resetLocal();
    this.lastEst = this.app.amcl.estimate();
    this.lastTruth = this.app.sim.truePose;
    this.updateStatus(0);
    this.drawMap();
  }

  aboutToDisappear(): void {
    this.stopTimer();
    this.app.ros.close();
  }

  private bytesToStr(b: Uint8Array): string {
    let s: string = '';
    for (let i: number = 0; i < b.length; i++) {
      s += String.fromCharCode(b[i]);
    }
    return s;
  }

  private wireRos(): void {
    this.app.ros.onState = (s: string) => {
      this.rosState = s;
    };
    this.app.ros.onOdom = (dx: number, dy: number, dth: number) => {
      this.pendingDx += dx;
      this.pendingDy += dy;
      this.pendingDth += dth;
    };
    this.app.ros.onScan = (scan: LaserScan) => {
      this.onRosScan(scan);
    };
  }

  private onRosScan(scan: LaserScan): void {
    if (!this.rosMode) {
      return;
    }
    if (this.pendingDx !== 0 || this.pendingDy !== 0 || this.pendingDth !== 0) {
      this.app.amcl.predict(new OdomDelta(this.pendingDx, this.pendingDy, this.pendingDth));
      this.pendingDx = 0;
      this.pendingDy = 0;
      this.pendingDth = 0;
    }
    const neff: number = this.app.amcl.update(scan);
    this.lastEst = this.app.amcl.estimate();
    this.updateStatus(neff);
    this.drawForeground();
  }

  private stopTimer(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
    this.running = false;
    this.buttonLabel = 'Start';
  }

  private updateStatus(neff: number): void {
    const est: Pose2D = this.app.amcl.estimate();
    const t: Pose2D = this.app.sim.truePose;
    const dx: number = est.x - t.x;
    const dy: number = est.y - t.y;
    const err: number = Math.sqrt(dx * dx + dy * dy);
    const spread: number = this.app.amcl.spread();
    this.status = 'err ' + err.toFixed(2) + '  neff ' + neff.toFixed(0)
      + '  n ' + this.app.amcl.particleCount()
      + '  spread ' + spread.toFixed(2)
      + '  (' + est.x.toFixed(1) + ',' + est.y.toFixed(1) + ')';
  }

  private loop(): void {
    const step: SimStep = this.app.sim.step(0.1);
    this.app.amcl.predict(step.delta);
    const neff: number = this.app.amcl.update(step.scan);
    this.lastEst = this.app.amcl.estimate();
    this.lastTruth = step.truth;
    this.updateStatus(neff);
    this.drawForeground();
  }

  private toggle(): void {
    if (this.rosMode) {
      return;
    }
    if (this.running) {
      this.stopTimer();
      return;
    }
    this.running = true;
    this.buttonLabel = 'Stop';
    this.timer = setInterval(() => {
      this.loop();
    }, 100);
  }

  private toggleRos(): void {
    if (this.rosMode) {
      this.app.ros.close();
      this.rosMode = false;
      this.rosState = 'ros idle';
      return;
    }
    this.stopTimer();
    this.rosMode = true;
    this.app.ros.connect(this.url);
  }

  private toggleBeam(): void {
    this.stopTimer();
    this.beamOn = !this.beamOn;
    this.app.setBeamModel(this.beamOn);
    this.drawForeground();
    this.updateStatus(0);
  }

  private global(): void {
    this.stopTimer();
    this.app.resetGlobal();
    this.drawForeground();
    this.updateStatus(0);
  }

  private reset(): void {
    this.stopTimer();
    this.app.resetLocal();
    this.drawForeground();
    this.updateStatus(0);
  }

  private toPx(v: number): number {
    return v / this.app.map.res;
  }

  private drawMap(): void {
    if (!this.mapReady) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.bgCtx;
    const w: number = this.app.map.width;
    const h: number = this.app.map.height;
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, w, h);
    for (let y: number = 0; y < h; y++) {
      for (let x: number = 0; x < w; x++) {
        const v: number = this.app.map.cells[y * w + x];
        if (v >= 50) {
          ctx.fillStyle = '#2b2b2b';
          ctx.fillRect(x, y, 1, 1);
        } else if (v < 0) {
          ctx.fillStyle = '#bdbdbd';
          ctx.fillRect(x, y, 1, 1);
        }
      }
    }
    ctx.strokeStyle = '#9aa0a6';
    ctx.lineWidth = 1;
    ctx.strokeRect(0.5, 0.5, w - 1, h - 1);
  }

  private drawForeground(): void {
    if (!this.fgReady) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.fgCtx;
    const w: number = this.app.map.width;
    const h: number = this.app.map.height;
    ctx.clearRect(0, 0, w, h);

    const ps: Particle[] = this.app.amcl.particles;
    ctx.fillStyle = 'rgba(20,110,240,0.55)';
    for (let i: number = 0; i < ps.length; i++) {
      const px: number = this.toPx(ps[i].x);
      const py: number = this.toPx(ps[i].y);
      ctx.fillRect(px - 1, py - 1, 2, 2);
    }

    const est: Pose2D = this.lastEst;
    const ex: number = this.toPx(est.x);
    const ey: number = this.toPx(est.y);
    ctx.strokeStyle = '#e53935';
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.arc(ex, ey, 5, 0, Math.PI * 2);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(ex, ey);
    ctx.lineTo(ex + Math.cos(est.th) * 10, ey + Math.sin(est.th) * 10);
    ctx.stroke();

    if (!this.rosMode) {
      const t: Pose2D = this.lastTruth;
      const tx: number = this.toPx(t.x);
      const ty: number = this.toPx(t.y);
      ctx.strokeStyle = '#2e7d32';
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.arc(tx, ty, 4, 0, Math.PI * 2);
      ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(tx, ty);
      ctx.lineTo(tx + Math.cos(t.th) * 9, ty + Math.sin(t.th) * 9);
      ctx.stroke();
    }
  }

  build() {
    Column({ space: 6 }) {
      Text(this.status)
        .fontSize(12)
        .width('100%')
        .fontColor('#1f1f1f')
      Text('map ' + this.mapInfo + '   ' + this.rosState)
        .fontSize(11)
        .width('100%')
        .fontColor('#5f6368')

      Stack() {
        Canvas(this.bgCtx)
          .width(320)
          .height(320)
          .backgroundColor('#ffffff')
          .onReady(() => {
            this.mapReady = true;
            this.drawMap();
          })
        Canvas(this.fgCtx)
          .width(320)
          .height(320)
          .onReady(() => {
            this.fgReady = true;
            this.drawForeground();
          })
      }
      .width(320)
      .height(320)

      Row({ space: 8 }) {
        Button(this.buttonLabel)
          .fontSize(12)
          .onClick(() => {
            this.toggle();
          })
        Button('Global')
          .fontSize(12)
          .onClick(() => {
            this.global();
          })
        Button('Reset')
          .fontSize(12)
          .onClick(() => {
            this.reset();
          })
        Button(this.beamOn ? 'Beam' : 'Field')
          .fontSize(12)
          .onClick(() => {
            this.toggleBeam();
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)

      Row({ space: 8 }) {
        TextInput({ text: this.url, placeholder: 'ws://host:9090' })
          .fontSize(12)
          .layoutWeight(1)
          .onChange((v: string) => {
            this.url = v;
          })
        Button(this.rosMode ? 'Disconnect' : 'Connect')
          .fontSize(12)
          .onClick(() => {
            this.toggleRos();
          })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(10)
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Start)
    .backgroundColor('#f2f3f5')
  }
}