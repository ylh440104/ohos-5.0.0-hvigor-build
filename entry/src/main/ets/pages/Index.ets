import { AppState } from '../amcl/AppState';
import { Pose2D } from '../amcl/Types';
import { SimStep } from '../amcl/Simulator';
import { Particle } from '../amcl/Amcl';

@Entry
@Component
struct Index {
  private app: AppState = new AppState();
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

  @State status: string = 'ready';
  @State buttonLabel: string = 'Start';

  aboutToAppear(): void {
    this.app.resetLocal();
    this.lastEst = this.app.amcl.estimate();
    this.lastTruth = this.app.sim.truePose;
    this.updateStatus(0);
  }

  aboutToDisappear(): void {
    this.stopTimer();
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
    this.status = 'err ' + err.toFixed(2) + ' m  neff ' + neff.toFixed(0)
      + '  spread ' + spread.toFixed(2) + '  pose ' + est.x.toFixed(1) + ','
      + est.y.toFixed(1);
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
    ctx.fillStyle = '#2b2b2b';
    for (let y: number = 0; y < h; y++) {
      for (let x: number = 0; x < w; x++) {
        if (this.app.map.cells[y * w + x] >= 50) {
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

  build() {
    Column({ space: 8 }) {
      Text(this.status)
        .fontSize(13)
        .width('100%')
        .textAlign(TextAlign.Start)
        .fontColor('#1f1f1f')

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

      Row({ space: 10 }) {
        Button(this.buttonLabel)
          .onClick(() => {
            this.toggle();
          })
        Button('Global')
          .onClick(() => {
            this.global();
          })
        Button('Reset')
          .onClick(() => {
            this.reset();
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Start)
    .backgroundColor('#f2f3f5')
  }
}