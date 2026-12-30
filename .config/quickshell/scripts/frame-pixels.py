#!/usr/bin/env python3
"""Pixels of a frozen frame for the color picker: frame-pixels.py <file.ppm> <cells>.

Reads "x y" lines and answers each with "x y" and the hex codes of the cells x cells block
around that pixel, row by row; "-" stands for a cell outside the image.
"""
import mmap
import re
import sys

HEADER_RE = re.compile(rb"P6\s+(\d+)\s+(\d+)\s+255\s")


def read_header(data):
    match = HEADER_RE.match(data[:64])
    if not match:
        raise ValueError("not an 8-bit PPM")
    return int(match[1]), int(match[2]), match.end()


def block(data, header, x, y, cells):
    width, height, start = header
    half = cells // 2
    out = []
    for row in range(y - half, y - half + cells):
        for col in range(x - half, x - half + cells):
            if 0 <= col < width and 0 <= row < height:
                at = start + 3 * (row * width + col)
                out.append("#" + data[at:at + 3].hex().upper())
            else:
                out.append("-")
    return out


def main(path, cells):
    with open(path, "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as data:
        header = read_header(data)
        for line in sys.stdin:
            x, y = map(int, line.split())
            print(x, y, *block(data, header, x, y, cells), flush=True)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]))
