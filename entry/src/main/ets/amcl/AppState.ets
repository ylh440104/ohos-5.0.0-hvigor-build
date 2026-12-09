import { AmclCore } from './AmclCore';
import { RosBridge } from './RosBridge';

export class AppState extends AmclCore {
  ros: RosBridge;

  constructor(pgm: Uint8Array | null, yaml: string) {
    super(pgm, yaml);
    this.ros = new RosBridge();
  }
}