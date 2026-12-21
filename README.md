# Soundtracker 128

Soundtracker 128 is a clean-room, three-channel AY-3-8912 music tracker and player for the **128K ZX Spectrum**. It runs on **[OpticOS](https://github.com/brixham99/OpticOS) 128K v1.2** (on its `SCREEN 1` display) and on a stock **Sinclair 128K Spectrum**. The player, the live displays, the pattern editor and the tape routines are all written in Z80 assembly, and the AY is driven from the 50 Hz interrupt.

It comes with three built-in tracks: **Penny Lane** (The Beatles), **Our House** (Madness) and **Ghostbusters** (Ray Parker Jr.).

(c) 2026 Optica Technology Design.

| | |
|---|---|
| ![Play mode: Our House with live oscilloscopes, VU bars and the scrolling pattern feed](screenshots/play_mode.png) | ![Edit mode: cursor on the highlighted row of Our House](screenshots/edit_mode.png) |
| **Play mode**: live scopes, VU bars and the scrolling pattern feed | **Edit mode**: the cursor sits on the highlighted centre row |

![Song saved to tape: SONG SAVED shown under the player footer](screenshots/song_saved.png)

**Tape save**: after `S`, the tracker returns and shows `SONG SAVED`.

All screen grabs are real captures from Fuse running the 128K machine with the OpticOS 128K v1.2 ROMs.

## Features

- **Three-channel AY synthesiser** with 12 instruments: pianos with major, minor, seventh and electric-piano chord arpeggios updated at 50 Hz, a lead voice and a piccolo trumpet with delayed vibrato, a walking bass, an AY hardware-envelope buzz bass, a sustained piano, and kick, snare and hi-hat drums made from tone and noise.
- **Live oscilloscopes and VU bars** for all three channels, drawn without flicker by hardware double buffering: the display alternates between the Bank 5 and Bank 7 screens of the 128K.
- **Scrolling pattern feed** of 11 rows, with the current row highlighted in the centre.
- **Built-in pattern editor**: move the cursor over notes, instruments and effects, enter notes from a piano-style keyboard, insert note-offs, clear cells, and change the pattern, octave and speed.
- **Tape save and load** of songs in the fixed-size `ST12` song format (7,452 bytes). A failed load puts the previous song back (`LOAD ERR - SONG RESTORED`).
- **Two builds**: an OpticBASIC loader for OpticOS, and a Sinclair BASIC loader for the stock 128K ROMs.

## Included tracks

| Track | OpticOS v1.2 | Sinclair 128K | Standalone song |
|---|---|---|---|
| Penny Lane (The Beatles) | `tape/soundtracker.tap`, `.tzx` | `tape/soundtracker_sinclair.tap`, `.tzx` | `tape/songs/penny_lane.tap` |
| Our House (Madness) | `tape/soundtracker_our_house.tap`, `.tzx` | `tape/soundtracker_our_house_sinclair.tap`, `.tzx` | `tape/songs/our_house.tap` |
| Ghostbusters (Ray Parker Jr.) | `tape/soundtracker_ghostbusters.tap`, `.tzx` | `tape/soundtracker_ghostbusters_sinclair.tap`, `.tzx` | `tape/songs/ghostbusters.tap` |

Each program tape starts with its own track already loaded. The standalone song tapes hold only a song, for loading into the tracker (see **Known issues** about `L`).

## Loading

- **OpticOS:** start a 128K machine with the OpticOS 128K v1.2 ROMs, for example
  `fuse --machine 128 --rom-128-0 opticos.rom --rom-128-1 opticos128ext.rom`.
  Open one of the OpticOS tapes (Media, Tape, Open), type `LOAD ""` and press ENTER. The program starts by itself.
- **Stock 128K Spectrum:** start a 128K machine with the Sinclair 128K ROMs, choose **128 BASIC**, open one of the `_sinclair` tapes, type `LOAD ""` and press ENTER.

The ROMs are not included. The OpticOS ROMs are on the [OpticOS v1.2 release](https://github.com/brixham99/OpticOS/releases/tag/v1.2).

## Controls

### Player

| Key | Action |
|---|---|
| SPACE | Pause / resume |
| 1, 2, 3 | Mute / unmute channel A, B, C |
| R | Restart the song |
| O / P | Previous / next position in the order list |
| E | Switch between play and edit mode |

### Edit mode

| Key | Action |
|---|---|
| Q or 7 | Cursor up one row |
| A or 6 | Cursor down one row |
| 5 or O | Cursor left (note, instrument and effect fields of channels A, B, C) |
| 8 or P | Cursor right |
| Z S X D C V G B H N J M | Notes of the current octave (piano layout: white keys on the bottom row, black keys on S, D, G, H, J) |
| W T Y U I | C, D, E, F and G in the octave above |
| ENTER or CAPS SHIFT + X | Note-off (`===`) |
| 0 | Clear the cell |
| 4 / 9 | Decrease / increase the field under the cursor (instrument, or cycle the effect); on the note field, change the current instrument |
| SYMBOL SHIFT + Y / U | Previous / next pattern at this order position |
| SYMBOL SHIFT + J / K | Octave down / up |
| SYMBOL SHIFT + O / P | Speed down / up |
| SYMBOL SHIFT + N / M | Order length -1 / +1 |

### Load and save

| Key | Action |
|---|---|
| S | Save the song to tape (while paused or in edit mode). The tracker returns with `SONG SAVED`. |
| L | Load a song from tape (while paused or in edit mode). See **Known issues**. |

Load and save are handled by the BASIC loader: the machine code returns to BASIC, which does the `LOAD` or `SAVE`, and then calls the tracker again.

## Song format

Songs use the `ST12` format: a 16-character title, two speed values (alternated each row for tempos between whole tick counts), an order list of up to 64 positions, 12 instrument records with a 256-byte envelope pool, and up to 24 patterns of 32 rows. Each row has three cells of note, instrument and effect. The source files are in `songs/`, and `tools/sngfmt.py` documents every field.

## Files

| File | What it is |
|---|---|
| `src/player.asm` | 50 Hz interrupt player and AY synthesiser |
| `src/display.asm` | Header, double-buffered oscilloscopes and VU bars |
| `src/tracker.asm` | Scrolling pattern feed |
| `src/editor.asm` | Keyboard handling, pattern editor, song load/save glue |
| `src/vars.asm`, `src/*.inc` | Variables, font, tables, note periods, song format |
| `src/loader.bas` | OpticBASIC loader (OpticOS build) |
| `src/loader_opticos.tap` | The same loader, tokenised by OpticOS v1.2, used by the build |
| `songs/*.sng` | The three songs in `ST12` format |
| `tools/build.py` | Builds all tapes |
| `tools/gen_inc.py`, `tools/font.py` | Generate `src/font.inc` and `src/tables.inc` |
| `tools/sngfmt.py` | `ST12` song format helpers |
| `tape/` | The built tapes |
| `screenshots/` | Screen grabs |

No ROM images, snapshots or third-party MIDI files are included.

## Building

You need Python 3 and [pasmo](https://pasmo.speccy.org/):

```
for s in penny_lane our_house ghostbusters; do python3 tools/build.py $s; done
```

If `pasmo` is not on your `PATH`, set `PASMO=/path/to/pasmo`. Each run writes the OpticOS and Sinclair tapes for that song into `tape/`, and all three standalone song tapes into `tape/songs/`. A rebuild gives exactly the tapes committed here.

## Known issues

- **Tape load (`L`) does not work yet.** Pressing `L` returns to BASIC and starts loading, but in Fuse it does not yet return cleanly to the tracker: on OpticOS it stops at the tape listing, and on the Sinclair ROM it falls back to the boot menu. This is under investigation. To hear another track, load its program tape instead.
- **Display rate.** Redrawing the three scopes and scrolling the pattern feed takes several frames of Z80 time, so the screen updates at roughly 8 frames a second rather than 50 Hz. The music itself runs at a steady 50 Hz.
- **Skipped row numbers.** Because the display updates more slowly than the music, the pattern feed can occasionally skip a row number.

Playback, the editor and tape save (`S`) have been checked in Fuse, including a byte-for-byte check of a saved song.

## Credits and licence

Soundtracker 128 is by Optica Technology Design. It contains no Sinclair, Amstrad or other third-party ROM code, and no ROM is included. Licensing follows OpticOS and Prism Rain; see [LICENSE](LICENSE). The arrangements of Penny Lane, Our House and Ghostbusters are transcriptions made for this project; the underlying compositions belong to their respective rights holders.

(c) 2026 Optica Technology Design.
