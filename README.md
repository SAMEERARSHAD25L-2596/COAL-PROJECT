# COAL-PROJECT
# Dr. Driving Lite

A small first-person driving game in 16-bit x86 assembly (NASM, DOS .COM program) for the
COAL final project, FAST NUCES Lahore. The player drives on a three-lane highway, avoids
traffic, and then parks the car in a marked bay.

## Team

| Partner | Roll no. | GitHub | Worked on |
|---|---|---|---|
| Partner 1 | _fill in_ | _fill in_ | _fill in (for example Phase 1 screen, road, cars)_ |
| Partner 2 | _fill in_ | _fill in_ | _fill in (for example Phase 2 logic, Phase 3 parking, README)_ |

## Files

| File | What it is |
|---|---|
| `phase1.asm` | Phase 1: static screen with the 8 elements and fixed values |
| `phase2.asm` | Phase 2: highway driving, traffic, collisions, time and fuel |
| `phase3.asm` | Phase 3 (final): menu, Highway level and Parking level |
| `bonus.asm` | Bonus: original Dr. Driving layout only (highway and parking screens, no gameplay) |
| `full.asm` | Complete game (menu, highway, parking) drawn with the bonus dashboard |
| `Architecture_Overview.docx` | Description of every routine |

Git tags: `phase1`, `phase2`, `phase3`.

## How to run

1. Install [NASM](https://www.nasm.us/) and [DOSBox](https://www.dosbox.com/).
2. Assemble a file (any of the five):

   ```
   nasm phase3.asm -o phase3.com
   ```

3. Start DOSBox, mount the folder and run it:

   ```
   mount c c:\path\to\project
   c:
   phase3.com
   ```

The game uses VGA mode 13h and hooks the keyboard interrupt, so run it in DOSBox (or pure DOS).

## Keys

| Key | Action |
|---|---|
| `1` | Menu: start the Highway level |
| `2` | Menu: start the Parking level |
| `ESC` | Go back to the menu; ESC in the menu exits to DOS |
| Up arrow | Accelerate |
| Space | Brake gradually to 0 |
| Left / Right arrow | Highway: move one lane (does nothing at the edge lane). Parking: steer left or right |
| Down arrow | Reverse, only when the speed is 0 |

## Levels

**Highway:** cover 1000 m before the time bar or the fuel runs out. Hitting a car stops the
car and costs 50 points. The score grows with the distance.

**Parking:** drive into the bay marked P without touching the parked cars or the cones. The
sensor bar changes from green to yellow to red as you get closer. Stop fully inside the bay
to win.

## Notes

- All routines have a comment block that explains their parameters and what they do.
- Parameters are passed on the stack (pushed first to last, removed with `ret n`).
- Video memory is at segment A000: the pixel (x, y) is at offset `y*320 + x`.
