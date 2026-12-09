import { OdomDelta } from './Types';
import { Rng } from './MathUtil';

export class MotionModel {
  alpha1: number;
  alpha2: number;
  alpha3: number;
  alpha4: number;

  constructor(alpha1: number, alpha2: number, alpha3: number, alpha4: number) {
    this.alpha1 = alpha1;
    this.alpha2 = alpha2;
    this.alpha3 = alpha3;
    this.alpha4 = alpha4;
  }

  decompose(delta: OdomDelta): OdomDelta {
    const trans: number = Math.sqrt(delta.dx * delta.dx + delta.dy * delta.dy);
    let rot1: number = 0;
    if (trans > 1e-6) {
      rot1 = Math.atan2(delta.dy, delta.dx);
    }
    const rot2: number = delta.dth - rot1;
    return new OdomDelta(rot1, trans, rot2);
  }

  sample(delta: OdomDelta, rng: Rng): OdomDelta {
    const d: OdomDelta = this.decompose(delta);
    const rot1: number = d.dx;
    const trans: number = d.dy;
    const rot2: number = d.dth;

    const sdRot1: number = Math.sqrt(this.alpha1 * rot1 * rot1 + this.alpha2 * trans * trans);
    const sdTrans: number = Math.sqrt(this.alpha3 * trans * trans + this.alpha4 * (rot1 * rot1 + rot2 * rot2));
    const sdRot2: number = Math.sqrt(this.alpha1 * rot2 * rot2 + this.alpha2 * trans * trans);

    const r1: number = rot1 + rng.nextGauss() * sdRot1;
    const t: number = trans + rng.nextGauss() * sdTrans;
    const r2: number = rot2 + rng.nextGauss() * sdRot2;

    const dx: number = Math.cos(r1) * t;
    const dy: number = Math.sin(r1) * t;
    return new OdomDelta(dx, dy, r1 + r2);
  }
}