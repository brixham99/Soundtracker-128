#!/usr/bin/env python3
"""Soundtracker 128 song binary format "ST12" (fixed size, loaded at $A000).

 offset size  field
 0      4     magic "ST12"
 4      1     version (1)
 5      16    title, ASCII, space padded
 21     1     speed A (ticks per row, 2..15)
 22     1     speed B (alternates with A each row; = A for constant speed)
 23     1     order length (1..64)
 24     1     loop position
 25     1     pattern count (1..24)
 26     2     reserved
 28     64    order list (pattern numbers)
 92     192   12 instrument records x 16 bytes (byte 0 flags, bytes 1-2 envelope
              pointer as an ABSOLUTE address inside this song image at $A000, ...)
 284    256   envelope pool
 540    6912  24 patterns x 288 bytes (32 rows x 3 channels x note,inst,fx)
 total  7452 bytes ($A000..$BD1B)
"""
import struct
SONG_BASE = 0xA080   # load address (file envelope pointers are still relative to $A000)
SONG_LEN = 7452
MAXPAT = 24
PAT = 288
O_TITLE, O_SPDA, O_SPDB, O_ORDLEN, O_LOOP, O_NPAT = 5, 21, 22, 23, 24, 25
O_ORDER, O_INST, O_ENV, O_PATS = 28, 92, 284, 540

def make_song(title, spda, spdb, order, loop, patterns, inst_records, env_pool, env_offsets_abs_old=None):
    """inst_records: list of 12 x 16 bytes, envelope pointer given as offset into env_pool."""
    b = bytearray(SONG_LEN)
    b[0:4] = b'ST12'; b[4] = 1
    b[O_TITLE:O_TITLE+16] = title.upper().ljust(16)[:16].encode()
    b[O_SPDA] = spda; b[O_SPDB] = spdb
    assert 1 <= len(order) <= 64
    b[O_ORDLEN] = len(order); b[O_LOOP] = loop
    assert 1 <= len(patterns) <= MAXPAT, len(patterns)
    b[O_NPAT] = len(patterns)
    b[O_ORDER:O_ORDER+len(order)] = bytes(order)
    assert len(env_pool) <= 256, len(env_pool)
    b[O_ENV:O_ENV+len(env_pool)] = bytes(env_pool)
    for k, rec in enumerate(inst_records):
        rec = bytearray(rec)
        off = rec[1] | rec[2] << 8
        a = 0xA000 + O_ENV + off   # file form: absolute for $A000
        rec[1] = a & 255; rec[2] = a >> 8
        b[O_INST+16*k:O_INST+16*k+16] = rec
    for p, pat in enumerate(patterns):
        assert len(pat) == PAT
        b[O_PATS+p*PAT:O_PATS+(p+1)*PAT] = bytes(pat)
    return bytes(b)

def tap_block(flag, payload):
    b = bytes([flag]) + payload
    c = 0
    for x in b: c ^= x
    b += bytes([c])
    return struct.pack('<H', len(b)) + b

def song_tap(song, name):
    hdr = bytes([3]) + name.ljust(10)[:10].encode() + struct.pack('<HHH', len(song), SONG_BASE, 0x8000)
    return tap_block(0, hdr) + tap_block(0xFF, song)

def read_tap(data):
    out = []; i = 0
    while i < len(data):
        n = data[i] | data[i+1] << 8
        out.append(data[i+2:i+2+n]); i += 2 + n
    return out
