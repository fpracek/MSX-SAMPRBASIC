// VDP helpers for the debugger: screen mode from the registers, addresses of the tables, memory references.

/** SCREEN number from the mode bits of R#0 and R#1 (M1 = R1 bit 4, M2 = R1 bit 3, M3 = R0 bit 1, M4 = R0 bit 2, M5 = R0 bit 3). */
export function screenMode(r: number[]): number {
  const m1 = (r[1] >> 4) & 1, m2 = (r[1] >> 3) & 1, m3 = (r[0] >> 1) & 1, m4 = (r[0] >> 2) & 1, m5 = (r[0] >> 3) & 1;
  if (m1) return 0; // text 1 (40 columns) or text 2 (80 columns, M3 = 1)
  if (m2) return 3; // multicolor
  switch ((m5 << 2) | (m4 << 1) | m3) {
    case 1: return 2;
    case 2: return 4;
    case 3: return 5;
    case 4: return 6;
    case 5: return 7;
    case 7: return 8;
    default: return 1;
  }
}

export interface VdpTable { name: string; addr: number; size: number; }

/** The tables of the screen the program had set: name, pattern, color, sprite attributes, colors and patterns. */
export function vdpTables(r: number[], msx2: boolean): VdpTable[] {
  const mode = screenMode(r);
  const t: VdpTable[] = [];
  const r10 = msx2 ? r[10] ?? 0 : 0, r11 = msx2 ? r[11] ?? 0 : 0;
  const text80 = mode === 0 && ((r[0] >> 1) & 1) === 1;
  if (mode >= 5) {
    const page = mode <= 6 ? (r[2] & 0x60) << 10 : (r[2] & 0x20) << 11; // 32 KB pages in SCREEN 5/6, 64 KB in SCREEN 7/8
    t.push({ name: "Bitmap (active page)", addr: page, size: 212 * (mode <= 6 ? 128 : 256) });
  } else if (text80) {
    t.push({ name: "Name table", addr: (r[2] & 0x0c) << 10, size: 80 * 24 });
    t.push({ name: "Color (blink) table", addr: ((r[3] & 0xf8) << 6) | ((r10 & 7) << 14), size: 270 });
    t.push({ name: "Pattern table", addr: (r[4] & 7) << 11, size: 2048 });
  } else {
    t.push({ name: "Name table", addr: (r[2] & 0x0f) << 10, size: mode === 0 ? 960 : 768 });
    if (mode === 1) t.push({ name: "Color table", addr: (r[3] << 6) | ((r10 & 7) << 14), size: 32 });
    if (mode === 2 || mode === 4) t.push({ name: "Color table", addr: ((r[3] & 0x80) << 6) | ((r10 & 7) << 14), size: 6144 });
    t.push({ name: "Pattern table", addr: mode === 2 || mode === 4 ? (r[4] & 4) << 11 : (r[4] & 7) << 11, size: mode === 2 || mode === 4 ? 6144 : 2048 });
  }
  if (mode >= 1) {
    const hi = (r11 & 3) << 15;
    const attr = mode >= 4 ? ((r[5] & 0xfc) << 7) | hi : ((r[5] & 0x7f) << 7) | hi;
    if (mode >= 4) t.push({ name: "Sprite colors", addr: (attr - 512) & 0x1ffff, size: 512 });
    t.push({ name: "Sprite attributes", addr: attr, size: 128 });
    t.push({ name: "Sprite patterns", addr: (r[6] & (mode >= 4 ? 0x3f : 7)) << 11, size: 2048 });
  }
  return t;
}

export const hex = (n: number, digits = 2): string => n.toString(16).toUpperCase().padStart(digits, "0");

/** Palette entry from the two bytes of "VDP palette": red/blue in the first, green in the second (3 bits each). */
export function paletteText(b0: number, b1: number): string {
  return `R${(b0 >> 4) & 7} G${b1 & 7} B${b0 & 7}`;
}

export type MemDevice = "vram" | "ram";

/** "vram", "vram:1800", "ram:C000" -> device and base address (hexadecimal). */
export function parseMemRef(ref: string): { dev: MemDevice; base: number } | undefined {
  const m = /^(vram|ram)(?::([0-9a-fA-F]+))?$/.exec(ref.trim());
  return m ? { dev: m[1] as MemDevice, base: m[2] ? parseInt(m[2], 16) : 0 } : undefined;
}
