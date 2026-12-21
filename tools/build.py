#!/usr/bin/env python3
"""Build Soundtracker 128 (player + editor, song in ST12 format at $A080).
 tape/soundtracker.tap/.tzx             OpticBASIC loader, boots with Penny Lane
 tape/soundtracker_sinclair.tap/.tzx    Sinclair BASIC loader, boots with Penny Lane
 tape/soundtracker_our_house*.tap ...   same, booting with Our House / Ghostbusters
 tape/songs/*.tap                       standalone song files for L (LOAD)
"""
import os, sys, struct, subprocess
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import shutil
# pasmo: $PASMO, or the first 'pasmo' on PATH
PASMO = os.environ.get('PASMO') or shutil.which('pasmo') or 'pasmo'
ORG = 0x8000
SONG = 0xA080
os.chdir(ROOT)
os.makedirs('build', exist_ok=True)
os.makedirs('tape/songs', exist_ok=True)
sys.path.insert(0, 'tools')
from sngfmt import SONG_LEN, song_tap, tap_block
subprocess.run([sys.executable, 'tools/gen_inc.py'], check=True, stdout=subprocess.DEVNULL)
src = os.path.join(ROOT, 'src')
songname = sys.argv[1] if len(sys.argv) > 1 else 'penny_lane'
with open(os.path.join(src, 'all.asm'), 'w') as f:
    for n in ('player.asm', 'display.asm', 'tracker.asm', 'editor.asm', 'vars.asm'):
        f.write(open(os.path.join(src, n)).read())
    f.write('\n        org $%04X\ndefault_song:\n        incbin "../songs/%s.sng"\n' % (SONG, songname))
    f.write('        org $BDF0\n        db 0,0,0\n')
out = '../build/st_%s.bin' % songname
subprocess.run([PASMO, '--bin', 'all.asm', out, 'all.sym'], cwd=src, check=True)
code = open(os.path.join(ROOT, 'build', 'st_%s.bin' % songname), 'rb').read()
assert len(code) == 0xBDF3 - ORG, hex(len(code))

def header(typ, name, length, p1, p2):
    return tap_block(0, bytes([typ]) + name.ljust(10)[:10].encode() + struct.pack('<HHH', length, p1, p2))
def write_tzx(path, tap):
    out = b'ZXTape!\x1a\x01\x14'; i = 0
    while i < len(tap):
        n = tap[i] | tap[i+1] << 8
        out += b'\x10' + struct.pack('<HH', 1000, n) + tap[i+2:i+2+n]; i += 2 + n
    open(path, 'wb').write(out)
def num(n):
    return str(n).encode() + bytes([0x0E, 0, 0, n & 255, n >> 8, 0])
def line(no, body):
    return struct.pack('>H', no) + struct.pack('<H', len(body) + 1) + body + b'\r'

def sinclair_loader():
    prog = line(10, bytes([0xFD]) + num(32767)) + \
           line(20, bytes([0xEF, 0x22, 0x22, 0xAF])) + \
           line(30, bytes([0xF4]) + num(48625) + b',' + num(0)) + \
           line(40, bytes([0xF9, 0xC0]) + num(32768)) + \
           line(50, bytes([0xF1]) + b'a' + bytes([0x3D, 0xBE]) + num(48624)) + \
           line(60, bytes([0xFA]) + b'a' + bytes([0x3D]) + num(1) + bytes([0xCB, 0xEF, 0x22, 0x22, 0xAF]) + num(41088)) + \
           line(70, bytes([0xFA]) + b'a' + bytes([0x3D]) + num(2) + bytes([0xCB, 0xF8, 0x22]) + b'SONG' + bytes([0x22, 0xAF]) + num(41088) + b',' + num(SONG_LEN)) + \
           line(80, bytes([0xF4]) + num(48625) + b',' + num(1)) + \
           line(90, bytes([0xEC]) + num(40))
    return header(0, 'st128', len(prog), 10, len(prog)) + tap_block(0xFF, prog)

def optic_loader():
    # The OpticBASIC loader (src/loader.bas) as saved by OpticOS v1.2 with
    # SAVE "soundtrk" AUTO start: a header block and an OpticBASIC program block.
    # It is kept tokenised in src/loader_opticos.tap so the build needs no ROMs.
    return open(os.path.join(ROOT, 'src', 'loader_opticos.tap'), 'rb').read()

suffix = '' if songname == 'penny_lane' else '_' + songname
codeblk = header(3, 'stcode', len(code), ORG, 0x8000) + tap_block(0xFF, code)
sin = sinclair_loader() + codeblk
open('tape/soundtracker%s_sinclair.tap' % suffix, 'wb').write(sin)
write_tzx('tape/soundtracker%s_sinclair.tzx' % suffix, sin)
tap = optic_loader() + codeblk
open('tape/soundtracker%s.tap' % suffix, 'wb').write(tap)
write_tzx('tape/soundtracker%s.tzx' % suffix, tap)
os.makedirs('tape/songs', exist_ok=True)
for s in ('penny_lane', 'our_house', 'ghostbusters'):
    p = 'songs/%s.sng' % s
    if os.path.exists(p):
        open('tape/songs/%s.tap' % s, 'wb').write(song_tap(open(p, 'rb').read(), s.replace('_', ' ').upper()))
print('image %d bytes' % len(code))
