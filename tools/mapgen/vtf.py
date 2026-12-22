"""Минимальная запись и чтение VTF 7.2 (DXT1 / DXT5) для сборки карты."""

import struct

import numpy as np

DXT1 = 13
DXT5 = 15

FLAG_CLAMPS = 0x4
FLAG_CLAMPT = 0x8
FLAG_NOMIP = 0x100
FLAG_NOLOD = 0x200
FLAG_EIGHTBITALPHA = 0x2000


def _blocks(img):
    h, w, c = img.shape
    bh, bw = (h + 3) // 4, (w + 3) // 4
    if h % 4 or w % 4:
        img = np.pad(img, ((0, bh * 4 - h), (0, bw * 4 - w), (0, 0)), mode="edge")
    return img.reshape(bh, 4, bw, 4, c).swapaxes(1, 2).reshape(bh * bw, 16, c)


def _to565(rgb):
    r = np.clip(np.round(rgb[..., 0] * 31 / 255), 0, 31).astype(np.uint16)
    g = np.clip(np.round(rgb[..., 1] * 63 / 255), 0, 63).astype(np.uint16)
    b = np.clip(np.round(rgb[..., 2] * 31 / 255), 0, 31).astype(np.uint16)
    return (r << 11) | (g << 5) | b


def _from565(v):
    r = (v >> 11) & 31
    g = (v >> 5) & 63
    b = v & 31
    return np.stack([(r << 3) | (r >> 2), (g << 2) | (g >> 4), (b << 3) | (b >> 2)],
                    axis=-1).astype(np.float32)


def _color_blocks(blocks):
    """blocks: (N, 16, 3) float -> (N, 8) uint8."""
    mean = blocks.mean(axis=1, keepdims=True)
    d = blocks - mean
    cov = np.einsum("nij,nik->njk", d, d)
    axis = np.ones((len(blocks), 3), dtype=np.float32)
    for _ in range(8):
        axis = np.einsum("njk,nk->nj", cov, axis)
        length = np.linalg.norm(axis, axis=1, keepdims=True)
        axis = np.where(length > 1e-6, axis / np.maximum(length, 1e-6), 0.577)
    proj = np.einsum("nij,nj->ni", d, axis)
    hi = mean[:, 0, :] + axis * proj.max(axis=1, keepdims=True)
    lo = mean[:, 0, :] + axis * proj.min(axis=1, keepdims=True)
    c0 = _to565(np.clip(hi, 0, 255))
    c1 = _to565(np.clip(lo, 0, 255))
    swap = c0 < c1
    c0, c1 = np.where(swap, c1, c0), np.where(swap, c0, c1)
    p0, p1 = _from565(c0), _from565(c1)
    palette = np.stack([p0, p1, (2 * p0 + p1) / 3, (p0 + 2 * p1) / 3], axis=1)
    dist = ((blocks[:, :, None, :] - palette[:, None, :, :]) ** 2).sum(axis=3)
    idx = dist.argmin(axis=2)
    idx[c0 == c1] = 0
    bits = np.zeros(len(blocks), dtype=np.uint32)
    for i in range(16):
        bits |= (idx[:, i].astype(np.uint32) << np.uint32(2 * i))
    out = np.empty((len(blocks), 8), dtype=np.uint8)
    out[:, 0:2] = c0.astype("<u2")[:, None].view(np.uint8).reshape(-1, 2)
    out[:, 2:4] = c1.astype("<u2")[:, None].view(np.uint8).reshape(-1, 2)
    out[:, 4:8] = bits.astype("<u4")[:, None].view(np.uint8).reshape(-1, 4)
    return out


def _alpha_blocks(alpha):
    """alpha: (N, 16) float -> (N, 8) uint8 (8 уровней)."""
    a0 = alpha.max(axis=1)
    a1 = alpha.min(axis=1)
    out = np.zeros((len(alpha), 8), dtype=np.uint8)
    out[:, 0] = np.round(a0)
    out[:, 1] = np.round(a1)
    a0 = out[:, 0].astype(np.float32)
    a1 = out[:, 1].astype(np.float32)
    levels = [a0, a1] + [((7 - i) * a0 + i * a1) / 7 for i in range(1, 7)]
    palette = np.stack(levels, axis=1)
    idx = np.abs(alpha[:, :, None] - palette[:, None, :]).argmin(axis=2)
    idx[out[:, 0] == out[:, 1]] = 0
    bits = np.zeros(len(alpha), dtype=np.uint64)
    for i in range(16):
        bits |= (idx[:, i].astype(np.uint64) << np.uint64(3 * i))
    for b in range(6):
        out[:, 2 + b] = ((bits >> np.uint64(8 * b)) & np.uint64(0xFF)).astype(np.uint8)
    return out


def compress(img, fmt):
    """img: (H, W, 4) uint8 -> bytes."""
    blocks = _blocks(img.astype(np.float32))
    color = _color_blocks(blocks[:, :, :3])
    if fmt == DXT1:
        return color.tobytes()
    alpha = _alpha_blocks(blocks[:, :, 3])
    return np.concatenate([alpha, color], axis=1).tobytes()


def downsample(img):
    h, w, c = img.shape
    if h > 1:
        img = (img[0::2] + img[1::2]) / 2
    if w > 1:
        img = (img[:, 0::2] + img[:, 1::2]) / 2
    return img


def write_vtf(path, rgba, alpha=False, flags=0):
    """rgba: (H, W, 3|4) uint8, стороны - степени двойки."""
    if rgba.shape[2] == 3:
        rgba = np.dstack([rgba, np.full(rgba.shape[:2], 255, np.uint8)])
    fmt = DXT5 if alpha else DXT1
    if alpha:
        flags |= FLAG_EIGHTBITALPHA
    h, w = rgba.shape[:2]
    mips = [rgba.astype(np.float32)]
    if not flags & FLAG_NOMIP:
        while mips[-1].shape[0] > 1 or mips[-1].shape[1] > 1:
            mips.append(downsample(mips[-1]))
    low = mips[0]
    while low.shape[0] > 16 or low.shape[1] > 16:
        low = downsample(low)
    linear = (rgba[:, :, :3].astype(np.float32) / 255) ** 2.2
    refl = linear.reshape(-1, 3).mean(axis=0)
    header = struct.pack("<4sIIIHHIHH4x3f4xfIBIBBH", b"VTF\0", 7, 2, 80, w, h,
                         flags, 1, 0, float(refl[0]), float(refl[1]),
                         float(refl[2]), 1.0, fmt, len(mips), DXT1,
                         low.shape[1], low.shape[0], 1)
    header += b"\0" * (80 - len(header))
    with open(path, "wb") as f:
        f.write(header)
        f.write(compress(np.round(low).astype(np.uint8), DXT1))
        for mip in reversed(mips):
            f.write(compress(np.round(mip).astype(np.uint8), fmt))


def _decode_color(data, bw, bh):
    arr = np.frombuffer(data, np.uint8).reshape(-1, 8)
    c0 = arr[:, 0].astype(np.uint16) | (arr[:, 1].astype(np.uint16) << 8)
    c1 = arr[:, 2].astype(np.uint16) | (arr[:, 3].astype(np.uint16) << 8)
    bits = np.frombuffer(arr[:, 4:8].tobytes(), "<u4")
    p0, p1 = _from565(c0), _from565(c1)
    pal = np.stack([p0, p1, (2 * p0 + p1) / 3, (p0 + 2 * p1) / 3], axis=1)
    idx = np.stack([(bits >> (2 * i)) & 3 for i in range(16)], axis=1)
    px = pal[np.arange(len(arr))[:, None], idx]
    return px.reshape(bh, bw, 4, 4, 3).swapaxes(1, 2).reshape(bh * 4, bw * 4, 3)


def read_vtf(path):
    """Возвращает (H, W, 4) uint8 самого крупного mip-уровня."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:4] != b"VTF\0":
        raise ValueError("не VTF: %s" % path)
    w, h = struct.unpack_from("<HH", data, 16)
    fmt = struct.unpack_from("<I", data, 52)[0]
    block = 8 if fmt == DXT1 else 16
    bw, bh = (w + 3) // 4, (h + 3) // 4
    top = data[len(data) - bw * bh * block:]
    if fmt == DXT1:
        rgb = _decode_color(top, bw, bh)
        alpha = np.full((bh * 4, bw * 4), 255.0)
    else:
        arr = np.frombuffer(top, np.uint8).reshape(-1, 16)
        rgb = _decode_color(arr[:, 8:].tobytes(), bw, bh)
        a0, a1 = arr[:, 0].astype(np.float32), arr[:, 1].astype(np.float32)
        bits = np.zeros(len(arr), dtype=np.uint64)
        for b in range(6):
            bits |= arr[:, 2 + b].astype(np.uint64) << np.uint64(8 * b)
        levels = [a0, a1] + [((7 - i) * a0 + i * a1) / 7 for i in range(1, 7)]
        pal = np.stack(levels, axis=1)
        idx = np.stack([((bits >> np.uint64(3 * i)) & np.uint64(7)).astype(np.int64)
                        for i in range(16)], axis=1)
        a = pal[np.arange(len(arr))[:, None], idx]
        alpha = a.reshape(bh, bw, 4, 4).swapaxes(1, 2).reshape(bh * 4, bw * 4)
    out = np.dstack([rgb, alpha])[:h, :w]
    return np.clip(np.round(out), 0, 255).astype(np.uint8)
