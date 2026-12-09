import { LaserScan, Pose2D } from './Types';

export interface ISensorModel {
  logLikelihood(pose: Pose2D, scan: LaserScan): number;
}