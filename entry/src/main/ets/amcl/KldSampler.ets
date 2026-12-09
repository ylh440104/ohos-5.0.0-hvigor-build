export class KldSampler {
  private binSize: number;
  private bins: Map<number, boolean>;
  private count: number;

  constructor(binSize: number) {
    this.binSize = binSize;
    this.bins = new Map<number, boolean>();
    this.count = 0;
  }

  reset(): void {
    this.bins.clear();
    this.count = 0;
  }

  add(x: number, y: number): void {
    const bx: number = Math.floor(x / this.binSize);
    const by: number = Math.floor(y / this.binSize);
    const key: number = bx * 73856093 + by * 19349663;
    if (!this.bins.has(key)) {
      this.bins.set(key, true);
      this.count++;
    }
  }

  binsUsed(): number {
    return this.count;
  }

  requiredSamples(epsilon: number, z: number): number {
    const k: number = this.count;
    if (k <= 1) {
      return 0;
    }
    const a: number = 2.0 / (9.0 * (k - 1));
    const b: number = Math.sqrt(a) * z;
    const c: number = 1.0 - a + b;
    const n: number = ((k - 1) / (2.0 * epsilon)) * c * c * c;
    if (!isFinite(n) || n < 0) {
      return 0;
    }
    return Math.ceil(n);
  }
}