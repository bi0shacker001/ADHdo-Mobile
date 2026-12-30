#!/usr/bin/env python3
"""Render the existing ADHdo product mark to the existing native icon slots.

Requires KDE ksvgtopng. Derived masks use the exact checkmark path from the
source mark, not a new logo. Temporary inputs stay in the branding directory.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
import os
import struct
import subprocess
import xml.etree.ElementTree as ET
import zlib

ROOT = Path(__file__).resolve().parent
APP = ROOT.parent / 'app'
NS = '{http://www.w3.org/2000/svg}'
source = ET.parse(ROOT / 'source/logo.svg').getroot()
check = source.find(NS + 'path')
assert check is not None
stroke = check.attrib['stroke-width']
path = check.attrib['d']
green = source.find(NS + 'rect').attrib['fill']

def svg(kind):
    if kind == 'logo':
        return (ROOT / 'source/logo.svg').read_text()
    bg = f'<rect width="256" height="256" fill="{green}"/>' if kind in ('opaque', 'background') else ''
    glyph = '' if kind == 'background' else f'<path d="{path}" fill="none" stroke="#fff" stroke-width="{stroke}" stroke-linecap="round" stroke-linejoin="round"/>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">{bg}{glyph}</svg>'

def chunk(kind, data):
    return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))

def opaque_rgb(png):
    """Remove only an all-opaque alpha channel, as required by iOS icons."""
    data = png.read_bytes()
    width, height, depth, colour, _, _, interlace = struct.unpack('>IIBBBBB', data[16:29])
    if colour == 2:
        return
    assert (depth, colour, interlace) == (8, 6, 0)
    pos, compressed = 8, b''
    while pos < len(data):
        length = struct.unpack('>I', data[pos:pos+4])[0]
        if data[pos+4:pos+8] == b'IDAT':
            compressed += data[pos+8:pos+8+length]
        pos += length + 12
    rows = zlib.decompress(compressed)
    stride = width * 4
    prev = bytearray(stride)
    rgb = bytearray()
    for y in range(height):
        row = bytearray(rows[y*(stride+1)+1:(y+1)*(stride+1)])
        mode = rows[y*(stride+1)]
        for i in range(stride):
            a = row[i-4] if i >= 4 else 0
            b = prev[i]
            c = prev[i-4] if i >= 4 else 0
            if mode == 1: pred = a
            elif mode == 2: pred = b
            elif mode == 3: pred = (a+b)//2
            elif mode == 4:
                p = a+b-c
                pred = min((a,b,c), key=lambda v: abs(p-v))
            else:
                assert mode == 0
                pred = 0
            row[i] = (row[i] + pred) & 255
        assert all(v == 255 for v in row[3::4])
        rgb.append(0)
        rgb.extend(v for i,v in enumerate(row) if i%4 != 3)
        prev = row
    header = struct.pack('>IIBBBBB',width,height,8,2,0,0,0)
    png.write_bytes(data[:8]+chunk(b'IHDR',header)+chunk(b'IDAT',zlib.compress(rgb,9))+chunk(b'IEND',b''))

def size(p):
    return struct.unpack('>II', p.read_bytes()[16:24])

with TemporaryDirectory(dir=ROOT, prefix='.icon-build-') as tmp:
    tmp = Path(tmp)
    for kind in ('logo','opaque','background','mask'):
        (tmp/f'{kind}.svg').write_text(svg(kind))
    def render(p, kind, rgb=False):
        w,h = size(p)
        subprocess.run(['ksvgtopng',str(w),str(h),str(tmp/f'{kind}.svg'),str(p)], check=True,
                       env={**os.environ,'QT_QPA_PLATFORM':'offscreen'})
        if rgb: opaque_rgb(p)
    for p in (APP/'assets/branding').rglob('*.png'):
        render(p,'logo')
    for p in (APP/'android/app/src/main/res').glob('drawable-*/ic_*.png'):
        if p.stem in ('ic_launcher_foreground','ic_launcher_monochrome','ic_notification'):
            render(p,'mask')
        elif p.stem == 'ic_launcher_background': render(p,'background')
    for p in (APP/'android/app/src/main/res').glob('mipmap-*/ic_launcher.png'):
        render(p,'logo')
    for p in (APP/'ios/Runner/Assets.xcassets/AppIcon.appiconset').glob('*.png'):
        render(p, 'opaque', rgb=True)
    variants = {'icon-android-legacy-1024':'logo','icon-background-1024':'background',
                'icon-foreground-1024':'mask','icon-monochrome-1024':'mask',
                'icon-ios-1024':'opaque','icon-ios-dark-1024':'opaque',
                'logo-1024':'logo','notification-960':'mask','play-icon-512':'opaque'}
    for name,kind in variants.items():
        render(ROOT/'png'/f'{name}.png',kind,rgb=kind=='opaque')
