export class Rng {
  private s: number;

  constructor(seed: number) {
    this.s = (seed >>> 0) === 0 ? 123456789 : (seed >>> 0);
  }

  next(): number {
    let x: number = this.s;
    x = (x ^ (x << 13)) >>> 0;
    x = (x ^ (x >>> 17)) >>> 0;
    x = (x ^ (x << 5)) >>> 0;
    this.s = x;
    return x / 4294967296.0;
  }

  nextGauss(): number {
    let u1: number = this.next();
    let u2: number = this.next();
    if (u1 < 1e-12) {
      u1 = 1e-12;
    }
    return Math.sqrt(-2.0 * Math.log(u1)) * Math.cos(2.0 * Math.PI * u2);
  }
}

export function wrapAngle(a: number): number {
  let r: number = a;
  while (r > Math.PI) {
    r -= 2.0 * Math.PI;
  }
  while (r < -Math.PI) {
    r += 2.0 * Math.PI;
  }
  return r;
}

export function clamp(v: number, lo: number, hi: number): number {
  if (v < lo) {
    return lo;
  }
  if (v > hi) {
    return hi;
  }
  return v;
}

export function zeros(n: number): number[] {
  const a: number[] = [];
  for (let i: number = 0; i < n; i++) {
    a.push(0);
  }
  return a;
}
