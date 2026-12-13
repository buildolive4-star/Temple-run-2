#!/usr/bin/env python3
"""
Pre-bakes crisp HD procedural PNG textures for Temple Run 2 into assets/textures/.
Eliminates 100% of startup CPU pixel-loop lag on Android phones while delivering
sharp 512x512 carved temple flagstones + 3D normal map + gold relief trim + jungle floor + soft blob shadow.
Uses pure Python standard library (zero external dependencies).
"""
import math
import struct
import zlib
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures"


def write_png_rgba(path: Path, w: int, h: int, pixels: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)  # Filter type 0 (None)
        start = y * stride
        raw.extend(pixels[start : start + stride])

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = bytearray(b"\x89PNG\r\n\x1a\n")
    png.extend(chunk(b"IHDR", ihdr))
    png.extend(chunk(b"IDAT", zlib.compress(bytes(raw), level=6)))
    png.extend(chunk(b"IEND", b""))
    path.write_bytes(bytes(png))


def hash2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) ^ 1274126177
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return float(n & 0x7FFF) / 32767.0


def clamp_byte(v: float) -> int:
    if v <= 0.0:
        return 0
    if v >= 1.0:
        return 255
    return int(v * 255.0 + 0.5)


def bake_temple_stone(sz: int = 512) -> None:
    albedo = bytearray(sz * sz * 4)
    normal = bytearray(sz * sz * 4)
    heights = [0.0] * (sz * sz)

    rows = 6
    cols = 4
    row_h = sz / rows
    col_w = sz / cols

    for y in range(sz):
        row_idx = int(y // row_h)
        row_ly = y - row_idx * row_h
        row_off = (col_w * 0.5) if (row_idx % 2 == 1) else 0.0
        dy_edge = min(row_ly, row_h - row_ly)

        for x in range(sz):
            sx = (x + row_off) % sz
            col_idx = int(sx // col_w)
            col_lx = sx - col_idx * col_w
            dx_edge = min(col_lx, col_w - col_lx)
            edge_d = min(dx_edge, dy_edge)

            tile_var = hash2(col_idx + 11, row_idx + 23)
            g_fine = hash2(x >> 1, y >> 1)
            g_med = hash2(x >> 3, y >> 3)
            g_coarse = hash2(x >> 5, y >> 5)

            crack_v = abs((col_lx - row_ly * 1.15) - (tile_var * 52.0 - 26.0))
            has_crack = tile_var > 0.66 and crack_v < 2.2

            h_val = 0.72 + (tile_var - 0.5) * 0.11 + (g_med - 0.5) * 0.09 + (g_fine - 0.5) * 0.04
            r = 0.54 + (tile_var - 0.5) * 0.13 + (g_med - 0.5) * 0.07
            g = 0.46 + (tile_var - 0.5) * 0.11 + (g_med - 0.5) * 0.06
            b = 0.35 + (tile_var - 0.5) * 0.09 + (g_med - 0.5) * 0.05

            if edge_d < 5.5:
                t = edge_d / 5.5
                h_val = 0.12 + (h_val - 0.12) * t
                moss_c = max(0.0, min(1.0, (g_coarse - 0.40) * 2.2))
                mr = 0.16 + 0.04 * moss_c
                mg = 0.14 + 0.24 * moss_c
                mb = 0.11 + 0.03 * moss_c
                r = mr + (r - mr) * t
                g = mg + (g - mg) * t
                b = mb + (b - mb) * t
            elif edge_d < 11.0:
                boost = (1.0 - (edge_d - 5.5) / 5.5) * 0.09
                r += boost
                g += boost * 0.92
                b += boost * 0.78
                h_val += 0.06

            if has_crack:
                h_val -= 0.24
                r *= 0.56
                g *= 0.56
                b *= 0.54

            u_norm = x / sz
            edge_moss = max(0.0, (0.14 - min(u_norm, 1.0 - u_norm)) / 0.14)
            moss_amt = max(0.0, min(0.75, edge_moss * (0.45 + g_coarse * 0.85)))
            if moss_amt > 0.05:
                r = r + (0.19 + g_med * 0.06 - r) * moss_amt
                g = g + (0.40 + g_med * 0.10 - g) * moss_amt
                b = b + (0.13 + g_med * 0.04 - b) * moss_amt

            idx = y * sz + x
            heights[idx] = max(0.0, min(1.0, h_val))
            p = idx * 4
            albedo[p] = clamp_byte(r)
            albedo[p + 1] = clamp_byte(g)
            albedo[p + 2] = clamp_byte(b)
            albedo[p + 3] = 255

    strength = 3.8
    for y in range(sz):
        ym = (y - 1) % sz
        yp = (y + 1) % sz
        row_off = y * sz
        ym_off = ym * sz
        yp_off = yp * sz
        for x in range(sz):
            xm = (x - 1) % sz
            xp = (x + 1) % sz
            dx = (heights[row_off + xp] - heights[row_off + xm]) * strength
            dy = (heights[yp_off + x] - heights[ym_off + x]) * strength
            inv_len = 1.0 / math.sqrt(dx * dx + dy * dy + 1.0)
            nx = -dx * inv_len
            ny = -dy * inv_len
            nz = inv_len
            p = (row_off + x) * 4
            normal[p] = clamp_byte(nx * 0.5 + 0.5)
            normal[p + 1] = clamp_byte(ny * 0.5 + 0.5)
            normal[p + 2] = clamp_byte(nz * 0.5 + 0.5)
            normal[p + 3] = 255

    write_png_rgba(OUT_DIR / "temple_stone_albedo.png", sz, sz, albedo)
    write_png_rgba(OUT_DIR / "temple_stone_normal.png", sz, sz, normal)


def bake_carved_trim(sz: int = 256) -> None:
    pixels = bytearray(sz * sz * 4)
    for y in range(sz):
        for x in range(sz):
            grain = hash2(x >> 2, y >> 2)
            block_line = (y % 64 < 5) or ((x + (y // 64) * 64) % 128 < 5)
            gold_band = (22 <= y <= 36) or (220 <= y <= 234)
            r = 0.56 + (grain - 0.5) * 0.11
            g = 0.45 + (grain - 0.5) * 0.09
            b = 0.30 + (grain - 0.5) * 0.06
            if gold_band and ((x // 16) % 2 == 0):
                r, g, b = 0.84, 0.65, 0.25
            elif block_line:
                r *= 0.46
                g *= 0.46
                b *= 0.44
            p = (y * sz + x) * 4
            pixels[p] = clamp_byte(r)
            pixels[p + 1] = clamp_byte(g)
            pixels[p + 2] = clamp_byte(b)
            pixels[p + 3] = 255
    write_png_rgba(OUT_DIR / "carved_trim_albedo.png", sz, sz, pixels)


def bake_jungle_ground(sz: int = 256) -> None:
    pixels = bytearray(sz * sz * 4)
    for y in range(sz):
        for x in range(sz):
            g1 = hash2(x >> 4, y >> 4)
            g2 = hash2(x >> 2, y >> 2)
            g3 = hash2(x >> 1, y >> 1)
            patch = g1 * 0.6 + g2 * 0.3 + g3 * 0.1
            r = 0.14 + (0.26 - 0.14) * patch
            g = 0.26 + (0.43 - 0.26) * patch
            b = 0.10 + (0.14 - 0.10) * patch
            if g1 > 0.78 and g2 > 0.55:
                r = 0.29 + g3 * 0.08
                g = 0.22 + g3 * 0.06
                b = 0.12 + g3 * 0.04
            p = (y * sz + x) * 4
            pixels[p] = clamp_byte(r)
            pixels[p + 1] = clamp_byte(g)
            pixels[p + 2] = clamp_byte(b)
            pixels[p + 3] = 255
    write_png_rgba(OUT_DIR / "jungle_ground_albedo.png", sz, sz, pixels)


def bake_blob_shadow(sz: int = 64) -> None:
    pixels = bytearray(sz * sz * 4)
    half = (sz - 1) * 0.5
    for y in range(sz):
        for x in range(sz):
            dx = (x - half) / half
            dy = (y - half) / half
            d = math.sqrt(dx * dx + dy * dy)
            alpha = max(0.0, 1.0 - d)
            alpha = alpha * alpha * 0.62
            p = (y * sz + x) * 4
            pixels[p] = 8
            pixels[p + 1] = 6
            pixels[p + 2] = 4
            pixels[p + 3] = clamp_byte(alpha)
    write_png_rgba(OUT_DIR / "blob_shadow.png", sz, sz, pixels)


def bake_snow_ground(sz: int = 256) -> None:
    pixels = bytearray(sz * sz * 4)
    for y in range(sz):
        for x in range(sz):
            g1 = hash2(x >> 4, y >> 4)
            g2 = hash2(x >> 2, y >> 2)
            g3 = hash2(x >> 1, y >> 1)
            drift = 0.5 + 0.5 * math.sin((x * 0.049) + math.cos(y * 0.049) * 1.4)
            patch = g1 * 0.45 + g2 * 0.25 + drift * 0.25 + g3 * 0.05
            r = 0.74 + (0.96 - 0.74) * patch
            g = 0.87 + (0.98 - 0.87) * patch
            b = 0.96 + (1.00 - 0.96) * patch
            if g1 < 0.22 and g2 < 0.45:
                r *= 0.84
                g *= 0.90
                b *= 0.97
            p = (y * sz + x) * 4
            pixels[p] = clamp_byte(r)
            pixels[p + 1] = clamp_byte(g)
            pixels[p + 2] = clamp_byte(b)
            pixels[p + 3] = 255
    write_png_rgba(OUT_DIR / "snow_ground_albedo.png", sz, sz, pixels)


def bake_ice_road(sz: int = 512) -> None:
    albedo = bytearray(sz * sz * 4)
    normal = bytearray(sz * sz * 4)
    heights = [0.0] * (sz * sz)

    rows = 8
    cols = 4
    row_h = sz / rows
    col_w = sz / cols

    for y in range(sz):
        row_idx = int(y // row_h)
        row_ly = y - row_idx * row_h
        row_off = (col_w * 0.5) if (row_idx % 2 == 1) else 0.0
        dy_edge = min(row_ly, row_h - row_ly)

        for x in range(sz):
            sx = (x + row_off) % sz
            col_idx = int(sx // col_w)
            col_lx = sx - col_idx * col_w
            dx_edge = min(col_lx, col_w - col_lx)
            edge_d = min(dx_edge, dy_edge)

            tile_var = hash2(col_idx + 31, row_idx + 47)
            g_fine = hash2(x >> 1, y >> 1)
            g_med = hash2(x >> 3, y >> 3)

            # Vibrant sapphire-cyan crystal ice blocks with frosted highlights
            shimmer = 0.5 + 0.5 * math.sin((col_lx * 0.10) + (row_ly * 0.08) + tile_var * 4.0)
            h_val = 0.78 + (tile_var - 0.5) * 0.08 + (g_med - 0.5) * 0.06 + (g_fine - 0.5) * 0.03
            r = 0.14 + tile_var * 0.10 + shimmer * 0.08 + (g_med - 0.5) * 0.04
            g = 0.56 + tile_var * 0.14 + shimmer * 0.12 + (g_med - 0.5) * 0.05
            b = 0.90 + tile_var * 0.08 + shimmer * 0.06

            if edge_d < 4.5:
                t = edge_d / 4.5
                h_val = 0.25 + (h_val - 0.25) * t
                # Frosted pale-ice mortar seams
                fr, fg, fb = 0.68, 0.90, 1.00
                r = fr + (r - fr) * t
                g = fg + (g - fg) * t
                b = fb + (b - fb) * t
            elif edge_d < 9.5:
                bevel = (1.0 - (edge_d - 4.5) / 5.0) * 0.14
                r += bevel * 0.85
                g += bevel * 0.95
                b += bevel
                h_val += 0.08

            # Crisp white snow dusting near outer edges of road
            u_norm = x / sz
            edge_snow = max(0.0, (0.11 - min(u_norm, 1.0 - u_norm)) / 0.11)
            snow_amt = max(0.0, min(0.65, edge_snow * (0.5 + g_med * 0.6)))
            if snow_amt > 0.04:
                r = r + (0.90 - r) * snow_amt
                g = g + (0.96 - g) * snow_amt
                b = b + (1.00 - b) * snow_amt

            idx = y * sz + x
            heights[idx] = max(0.0, min(1.0, h_val))
            p = idx * 4
            albedo[p] = clamp_byte(r)
            albedo[p + 1] = clamp_byte(g)
            albedo[p + 2] = clamp_byte(b)
            albedo[p + 3] = 255

    strength = 2.8
    for y in range(sz):
        ym = (y - 1) % sz
        yp = (y + 1) % sz
        row_off = y * sz
        ym_off = ym * sz
        yp_off = yp * sz
        for x in range(sz):
            xm = (x - 1) % sz
            xp = (x + 1) % sz
            dx = (heights[row_off + xp] - heights[row_off + xm]) * strength
            dy = (heights[yp_off + x] - heights[ym_off + x]) * strength
            inv_len = 1.0 / math.sqrt(dx * dx + dy * dy + 1.0)
            p = (row_off + x) * 4
            normal[p] = clamp_byte((-dx * inv_len) * 0.5 + 0.5)
            normal[p + 1] = clamp_byte((-dy * inv_len) * 0.5 + 0.5)
            normal[p + 2] = clamp_byte(inv_len * 0.5 + 0.5)
            normal[p + 3] = 255

    write_png_rgba(OUT_DIR / "ice_road_albedo.png", sz, sz, albedo)
    write_png_rgba(OUT_DIR / "ice_road_normal.png", sz, sz, normal)


def bake_ice_trim(sz: int = 256) -> None:
    pixels = bytearray(sz * sz * 4)
    for y in range(sz):
        for x in range(sz):
            grain = hash2(x >> 2, y >> 2)
            block_line = (y % 64 < 4) or ((x + (y // 64) * 64) % 128 < 4)
            snow_cap = y < 44
            r = 0.24 + (grain - 0.5) * 0.08
            g = 0.64 + (grain - 0.5) * 0.09
            b = 0.94 + (grain - 0.5) * 0.05
            if snow_cap:
                r, g, b = 0.88 + grain * 0.08, 0.95 + grain * 0.04, 1.0
            elif block_line:
                r *= 0.62
                g *= 0.72
                b *= 0.88
            p = (y * sz + x) * 4
            pixels[p] = clamp_byte(r)
            pixels[p + 1] = clamp_byte(g)
            pixels[p + 2] = clamp_byte(b)
            pixels[p + 3] = 255
    write_png_rgba(OUT_DIR / "ice_trim_albedo.png", sz, sz, pixels)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bake_temple_stone(512)
    bake_carved_trim(256)
    bake_jungle_ground(256)
    bake_snow_ground(256)
    bake_ice_road(512)
    bake_ice_trim(256)
    bake_blob_shadow(64)
    print(f"[BakeTextures] Baked 9 HD PNG textures into {OUT_DIR}")


if __name__ == "__main__":
    main()
