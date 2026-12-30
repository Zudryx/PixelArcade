# Pixel Arcade 0.12.0

![Pixel Arcade](media/logo.png)

An arcade of original NES-style games, played inside **WoW Forever**. Open it with `/pixel`, pick a cabinet, and play while you wait for a queue, a flight or a respawn. The joystick button on the minimap opens it too, and taking a flight path pops up an offer to play.

Free and open source under the GNU GPL v3 or later. Copyright © 2026 Zudryx.

## The games

**Fel Drift.** A fighter adrift in the Twisting Nether, flying your faction's colors: a blue-and-gold Alliance fighter or a red-and-black Horde one, picked from your character (`/pixel faction` changes it). Turn, thrust and fire fel bolts. Big fel rocks break into smaller ones, and the smallest crumble away. Space wraps around at the edges. A fel imp on a spinning disc raids now and then and shoots back. Blink jumps you to a random spot when you're cornered.

| Key | Action |
|---|---|
| Left / Right (or A / D) | Turn |
| Up (or W) | Thrust |
| Space (or K) | Fire |
| Down (or S) | Blink |

**Tanaris Outlaws.** A dwarven rifleman marches up the main street of a desert town lined with stores, saloons, adobe houses and banks, with porches, stairs, hitching posts and troughs. He shoots like the classic two-button Western shooters: both guns at once, as twin shots with a gap between them. Shots only carry so far. Bandits walk in from the north and step out of the alleys between buildings, riflemen lean out of windows, and goblins throw bombs that land where you stood. Barrels break open for boots (walk faster), a rifle (shots carry further), bullets (shots fly faster) and ale (an extra life). Losing a life costs one of each. Now and then a barrel holds a horse: faster than any boots, it takes three hits for you, and catching one clears the street of bullets.

Five places to clean up, each with its own boss: Tanaris Town, Thousand Needles, Steamwheedle Docks, Gadgetzan by Night and the Goblin Fort. Each is a fixed map, the same every run: mostly open street, with fences, rocks, tents or water channels (crossed on bridges) in the way, and barrels with set contents. Every stage opens on the boss's wanted poster, and one copy is hidden on the street: shoot the right patch of ground to find it. Without it the boss never shows. Beat all five for the victory screen, then the outlaws come back tougher.

**Flats Rally.** Goblin motocross at the Shimmering Flats. X is the gas and Z the turbo, which is faster but heats the engine: overheat and you stall at the side of the track until it cools, unless you ride over the cyan chevrons that cool it at once. Up and down change lanes; in the air, left and right tilt the bike, and a landing that matches the slope keeps your speed while a bad one throws you (tap X to run back to the bike). Gnome riders share the track; run into one from behind and you go down. Five tracks, each a qualifier and a main race of two laps: finish third or better against the clock to go on.

**Deatholme** (in testing: stages 1 to 3 so far). A blood elf hunter with a fel-chain whip fights the Scourge along the Ghostlands road, played like the classic castle-crawling platformers. Z cracks the whip, forward only and after a short wind-up (down + Z cracks it low); X jumps, in a fixed arc you can't steer. Press up at a staircase to climb it. Whip the arcane lamps for shards, fel crystals (which upgrade the whip twice), food and a thrown weapon, a dagger or an axe: up + Z throws it, for a shard each. A hit knocks you back, so mind the pits. Ghouls claw up out of the road, plague bats swoop in and Ghostclaw lynxes pounce; the Wailing Banshee waits in the courtyard at the end. Stage 2 climbs Windrunner Spire: Fallen Rangers loose arrows from the gallery, acolytes hurl fel bolts, shades drift through the walls, loose blocks drop from overhead, and the Great Gargoyle sweeps the top hall dropping stone shards. New finds: Sunwell water (holy fire on the floor that holds foes as it burns), the hourglass (stops time, five shards), double and triple shot, an invisibility potion and the Naaru light, which fells every foe on screen. Stage 3 crosses the Dead Scar under the Twin Ziggurats: skeletons hurl bones, plague horrors heave themselves out of the sludge pools, skull totems spit fel fire, and Knucklerot and Luzran wait together at the end, sharing one health bar. Every boss reels back when you strike it and can't hurt you while it does. Losing a life costs the whip upgrades, the thrown weapon and the shards, and the clock runs out at 300.

**Pausing.** P or Esc pauses a game. The pause menu goes back to the game, to the arcade menu, or closes the arcade.

**High scores.** HIGH SCORES on the arcade menu shows ten places per game, with the name of the character who set each one: every character on your account. A second table, GUILD AND GROUP, fills with the best scores of guildmates and group members who also have Pixel Arcade; the copies trade scores in the background with the game's addon messages (never in combat or inside instances). `/pixel share off` turns that off.

| Key | Action |
|---|---|
| Arrows (or W A S D) | Walk |
| Z (or J), the "B button" | Fire up and to the left |
| X (or K), the "A button" | Fire up and to the right |
| Z + X together | Fire straight ahead |

Each game keeps its five best scores.

## How it behaves

- While the arcade window is open and a game or the menu is on screen, it takes the keyboard, so the arrow keys and space steer the game, not your character.
- **Esc** pauses a game and gives the keyboard back. Click the screen to play on; right-click to go back to the menu.
- Entering combat pauses the game at once and gives the keyboard back. You can't play on until combat ends.
- **M** mutes the sound while playing.
- The screen has a CRT look: scanlines and an old TV's darker, rounded corners. WoW addons can't run screen shaders, so it's an overlay, not a curved picture. `/pixel crt` changes it.

## Commands

```
/pixel                open or close the arcade
/pixel scale 1-6      screen size (2 is the default); or drag the window's corner
/pixel sound on|off   sound effects
/pixel faction auto|horde|alliance   which fighter flies in Fel Drift
/pixel crt soft|strong|off   the CRT look (soft is the default)
/pixel scores         your best scores
/pixel share on|off   trade high scores with your guild and group
/pixel minimap on|off the minimap button
/pixel flight on|off  the popup that offers a game on flight paths
/pixel errors         anything that went wrong
/pixel reset          put the window back in the middle
```

## Install

Unzip into `World of Warcraft/_forever_/Interface/AddOns/`, so the `PixelArcade` folder sits directly inside `AddOns`, and restart the game.

## For developers

- `tools/make_art.py` draws every sprite under the NES's own rules: NES palette colors only, at most 3 colors per sprite (4 for the hero and the boss) and 4 per background tile, one pixel size everywhere, no automatic shading. It stops if a sprite breaks its color limit. It draws every sprite from text pixel grids and packs the sprite sheet (`Art/Sheet.tga`) and its layout (`Atlas.lua`). `tools/make_sounds.py` synthesizes the chiptune sound effects.
- `texlua test/harness.lua` runs the tests: both games played step by step, long random runs on several seeds, and the arcade window driven through a mock of the game's interface.
- `test/snapshot.lua` with `tools/render_snapshot.py` rebuilds what a game draws as an image, to check the screen without the game.
- A new game is one file in `Games/` that calls `ns.RegisterGame` with `New`, `Update` and `Draw`.

All art, sound and game names are original. The games are inspired by classic arcade genres, not copies of any particular game.
