import { OccupancyMap } from './OccupancyMap';

export class MapMeta {
  resolution: number = 0.05;
  originX: number = 0.0;
  originY: number = 0.0;
  negate: boolean = false;
  occupiedThresh: number = 0.65;
  freeThresh: number = 0.196;
}

function parseNumber(text: string): number {
  const v: number = Number(text.trim());
  if (isNaN(v)) {
    return 0;
  }
  return v;
}

export function parseMeta(yaml: string): MapMeta {
  const meta: MapMeta = new MapMeta();
  const lines: string[] = yaml.split('\n');
  for (let i: number = 0; i < lines.length; i++) {
    const line: string = lines[i];
    const p: number = line.indexOf(':');
    if (p <= 0) {
      continue;
    }
    const key: string = line.substring(0, p).trim();
    const value: string = line.substring(p + 1).trim();
    if (key === 'resolution') {
      meta.resolution = parseNumber(value);
    } else if (key === 'negate') {
      meta.negate = value === '1' || value.toLowerCase() === 'true';
    } else if (key === 'occupied_thresh') {
      meta.occupiedThresh = parseNumber(value);
    } else if (key === 'free_thresh') {
      meta.freeThresh = parseNumber(value);
    } else if (key === 'origin') {
      const parts: string[] = value.replace('[', '').replace(']', '').split(',');
      if (parts.length >= 2) {
        meta.originX = parseNumber(parts[0]);
        meta.originY = parseNumber(parts[1]);
      }
    }
  }
  return meta;
}

class PgmHeader {
  width: number = 0;
  height: number = 0;
  maxval: number = 255;
  binary: boolean = false;
  dataStart: number = 0;
}

function readToken(bytes: Uint8Array, pos: number): number[] {
  let i: number = pos;
  while (i < bytes.length && (bytes[i] === 32 || bytes[i] === 9 || bytes[i] === 10 || bytes[i] === 13)) {
    i++;
  }
  let value: number = 0;
  let digits: number = 0;
  while (i < bytes.length && bytes[i] >= 48 && bytes[i] <= 57) {
    value = value * 10 + (bytes[i] - 48);
    i++;
    digits++;
  }
  if (digits === 0) {
    return [-1, i];
  }
  return [value, i];
}

function parseHeader(bytes: Uint8Array): PgmHeader {
  const h: PgmHeader = new PgmHeader();
  let pos: number = 0;
  let tokenIndex: number = 0;
  while (pos < bytes.length && tokenIndex < 4) {
    while (pos < bytes.length && (bytes[pos] === 32 || bytes[pos] === 9 || bytes[pos] === 10 || bytes[pos] === 13 || bytes[pos] === 35)) {
      if (bytes[pos] === 35) {
        while (pos < bytes.length && bytes[pos] !== 10) {
          pos++;
        }
      } else {
        pos++;
      }
    }
    if (pos >= bytes.length) {
      break;
    }
    if (tokenIndex === 0) {
      if (bytes[pos] === 80 && pos + 1 < bytes.length) {
        h.binary = bytes[pos + 1] === 53;
        pos += 2;
        tokenIndex++;
        continue;
      }
      break;
    }
    const r: number[] = readToken(bytes, pos);
    if (r[0] < 0) {
      break;
    }
    if (tokenIndex === 1) {
      h.width = r[0];
    } else if (tokenIndex === 2) {
      h.height = r[0];
    } else if (tokenIndex === 3) {
      h.maxval = r[0];
      pos = r[1];
      tokenIndex++;
      break;
    }
    pos = r[1];
    tokenIndex++;
  }
  while (pos < bytes.length && (bytes[pos] === 32 || bytes[pos] === 9 || bytes[pos] === 10 || bytes[pos] === 13)) {
    pos++;
  }
  h.dataStart = pos;
  return h;
}

export function parseMap(pgm: Uint8Array, yaml: string): OccupancyMap {
  const meta: MapMeta = parseMeta(yaml);
  const h: PgmHeader = parseHeader(pgm);
  if (h.width <= 0 || h.height <= 0) {
    throw new Error('invalid pgm header');
  }
  const map: OccupancyMap = new OccupancyMap(h.width, h.height, Math.max(meta.resolution, 1e-3),
    meta.originX, meta.originY);
  const span: number = h.maxval > 0 ? h.maxval : 255;
  const occCut: number = (1.0 - meta.occupiedThresh) * span;
  const freeCut: number = (1.0 - meta.freeThresh) * span;
  const total: number = h.width * h.height;

  if (h.binary) {
    for (let i: number = 0; i < total; i++) {
      const p: number = h.dataStart + i;
      if (p >= pgm.length) {
        break;
      }
      map.cells[i] = classify(pgm[p], occCut, freeCut, meta.negate);
    }
  } else {
    let pos: number = h.dataStart;
    for (let i: number = 0; i < total; i++) {
      const r: number[] = readToken(pgm, pos);
      if (r[0] < 0) {
        break;
      }
      pos = r[1];
      map.cells[i] = classify(r[0], occCut, freeCut, meta.negate);
    }
  }
  return map;
}

function classify(raw: number, occCut: number, freeCut: number, negate: boolean): number {
  let v: number = raw;
  if (negate) {
    v = 255 - v;
  }
  if (v <= occCut) {
    return 100;
  }
  if (v <= freeCut) {
    return -1;
  }
  return 0;
}