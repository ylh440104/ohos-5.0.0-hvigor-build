export class Pose2D {
  x: number;
  y: number;
  th: number;

  constructor(x: number, y: number, th: number) {
    this.x = x;
    this.y = y;
    this.th = th;
  }

  clone(): Pose2D {
    return new Pose2D(this.x, this.y, this.th);
  }
}

export class OdomDelta {
  dx: number;
  dy: number;
  dth: number;

  constructor(dx: number, dy: number, dth: number) {
    this.dx = dx;
    this.dy = dy;
    this.dth = dth;
  }
}

export class LaserScan {
  angles: number[];
  ranges: number[];
  maxRange: number;
  rangeMin: number;

  constructor(angles: number[], ranges: number[], maxRange: number, rangeMin: number) {
    this.angles = angles;
    this.ranges = ranges;
    this.maxRange = maxRange;
    this.rangeMin = rangeMin;
  }
}

export class Point2D {
  x: number;
  y: number;

  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}