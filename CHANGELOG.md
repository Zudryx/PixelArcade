# Changelog

Pixel Arcade was called Pixelwright up to 0.7.4.

## Unreleased

- New game, in testing: Deatholme, stage 1 (the Ghostlands road and the Wailing Banshee). A blood elf hunter with a fel-chain whip, played like the classic castle-crawling platformers: delayed forward whip and low whip, fixed jump arc, stairs, knockback, arcane shards for the thrown dagger and axe, two whip upgrades, a stage timer.
- Deatholme stage 2: Windrunner Spire, with the Great Gargoyle. Fallen Rangers, acolytes, shades and gargoyles; a broken gallery and loose blocks overhead. Clearing stage 1 now leads into it, keeping your whip, thrown weapon and shards.
- Deatholme stage 3: the Dead Scar, ending with Knucklerot and Luzran together. Skeletons, plague horrors that leap from the sludge pools, skull totems, plague pools to cross on broken slabs.
- Fixed: Deatholme's bosses had no recoil, so the Wailing Banshee kept coming and hit you even when your whip hit her first. Now a struck boss reels back and can't hurt you while it does; the Banshee then picks a new spot away from you, the Great Gargoyle wheels away.
- New Deatholme finds: Sunwell water, the hourglass, double and triple shot, the invisibility potion and the Naaru light.
- The arcade menu's rows are a little closer together, to fit four games.
- Fixed: the high scores screen's note had a comma the pixel font can't draw.

## 0.12.0

- Fixed: closing the window while a game was paused, then opening it again, left the arrow keys working the game world instead of the pause menu. The window now takes the keyboard back whenever it opens (outside combat).
- New: a minimap button. Click to open the arcade, drag it around the minimap's edge. `/pixel minimap on|off`.
- New: a small "A long flight?" popup when you take a flight path, with a button that opens the arcade. It shows once per flight and never opens anything by itself. `/pixel flight on|off`.
- New logo: the gold PIXEL wordmark. The addon icon (AddOns list, minimap button, flight popup) is now the joystick coin.

## 0.11.0
- New game: Flats Rally, goblin motocross at the Shimmering Flats, played like the classic side-view motocross racers. X is the gas (let go to brake), Z the turbo, which is faster but heats the engine; overheat and the bike stalls at the side of the track until it cools, and the cyan chevrons cool it at once. Up and down change lanes; in the air, left lifts the front and right drops it. Land matching the slope to keep your speed; land badly and you're thrown, then tap X to run back to the bike. Mud slows you; low bumps only rattle you.
- Gnome riders share the track: run into one from behind and you go down, and one that runs into you from behind goes down himself (the purple chasers try it on purpose).
- Five tracks, each raced as a qualifier and then a main race, two laps each. Finish third or better against the clock to go on; fourth ends the game. After the fifth track the tracks come round again, with quicker times to beat. The times to beat were measured by racing a bot round each track, with more slack on the early tracks.
- Tanaris Outlaws: outlaws no longer walk across the docks' water; they head for a bridge and cross there.

## 0.10.0
- Tanaris Outlaws' five places are fixed maps now, laid out after the stage maps of the classic Western shooters: the same street, hidden poster, barrels and outlaws every run, so they can be learned. The streets are longer (3,000 pixels) and mostly open, with buildings or rocks in clusters at one side or the other.
- Things in the street block the way: fences in the towns, rock spires and mesas in the canyon, crate stacks on the docks, tents and powder kegs at the fort. Shots fly over them. If the scrolling street pins you against the bottom of the screen, you're shoved sideways to open ground.
- The docks are crossed by wide water channels you can only cross on their bridges.
- Barrels sit where the map puts them, each with set contents (boots, rifle, bullets, ale, the horse, or nothing).
- Everything is drawn at an angle now, as in the classics: buildings show their roof, their two-storey wall facing the street and their front, with porch roofs and posts leaning the same way; the fort's palisade stands up with guard towers above it; fences are seen from the side; the docks show the far pier's face. The ground is gritty, rocks and mesas are shaded, and scrub, pebbles and cacti dot the open ground.
- Each place's outlaws wear its own colours: canyon raiders, a pirate crew on the docks, the walking dead by night and goblin soldiers at the fort.

## 0.9.0
- Tanaris Outlaws has five places, each with its own scenery, street and boss: Tanaris Town (Gorruk, blunderbuss), Thousand Needles (Tusks McGraw, axes that fly out and come back), Steamwheedle Docks (Big Karz, cannonballs that burst), Gadgetzan by Night (Old Maggot, twin pistols, darting side to side) and the Goblin Fort (Grimjaw in a shredder, a sweeping gatling gun). Beating all five brings a victory screen, then round 2 starts over, tougher.
- A keyboard pause menu: P or Esc pauses; RESUME, MAIN MENU or CLOSE ARCADE with the arrows and Space. Esc in the pause menu goes back to the game instead of closing the arcade.
- High score tables: the menu has HIGH SCORES, ten places per game, each with the name of the character who set it (every character on this account). Game over shows the table with your new score flashing.
- Scores shared with your guild and group: copies of the arcade trade their best scores in the background, for a second table, GUILD AND GROUP. Quiet in combat and in instances; /pixel share off turns it off.

## 0.8.0
- Renamed from Pixelwright to Pixel Arcade. The addon folder is now `PixelArcade`; delete the old `Pixelwright` folder. Saved settings and high scores start fresh under the new name. `/pixel` still opens it, and `/pixelarcade` does too.
- Tanaris Outlaws, wanted posters: each stage opens on the boss's poster (his name, weapon and reward). One copy is hidden on the street; shoot the right patch of ground three times and it turns up. Without it the boss never shows and the street starts over.
- Tanaris Outlaws, the horse: one barrel in every stage hides a horse, and barrels drop one now and then. Catching it sweeps every bullet off the street. Riding is faster than any boots, and the horse takes three hits for you; when it falls you get a moment's grace. You're a bigger target on horseback, and riding into a barrel costs the horse a hit.

## 0.7.4
- Tanaris Outlaws: the outlaws now visibly carry their weapons. Bandits hold a revolver in each hand and swing it out to aim, the brute carries a rifle and levels it from the hip, the window rifleman has a longer rifle, and the ogre chief wields a blunderbuss instead of a club.

## 0.7.3
- Tanaris Outlaws: enemy bullets are bigger and easier to see: an orange slug with a yellow glint and a black rim, in place of the small black dot. How close a bullet must come to hit you is unchanged.

## 0.7.2
- The arcade window can be resized: drag the grip in its bottom-right corner. The game keeps its shape, sizes snap to quarter steps (whole steps look crispest), and the window never grows past your screen. /pixel scale also accepts sizes above 4 now, up to what fits.

## 0.7.1
- New aiming poses for the rifleman: shooting left or right, he now holds both guns out to that side at shoulder height with his feet planted, instead of one arm thrown up and a leg kicked out.

## 0.7.0
- Tanaris Outlaws is back, with every character redrawn. Bodies are now built from rounded shapes in real poses instead of stacked blocks, with black kept for creases, belts and a shadow on the sand, the way the old arcade gunslingers looked.
- The rifleman turns to face where he shoots: one pose for up-left, one for straight ahead, one for up-right, each with its own walking frames.
- A second kind of bandit: a shirtless brute in red trousers. He walks in the middle of bandit groups and steps out of alleys.
- New goblin bomber (holding a lit bomb overhead), window rifleman and ogre chief art.

## 0.6.0
- Tanaris Outlaws is removed: it didn't come close enough to the classic it was inspired by. Its art and sounds are gone with it, so the addon is much smaller again. Fel Drift stays, and new games will be added in its place.

## 0.5.0
- Tanaris Outlaws now plays like the classic two-button NES Western shooter:
  - Z (or J) is the B button and fires up and to the left; X (or K) is the A button and fires up and to the right; both together fire straight ahead. The diagonals are at 45 degrees.
  - Both guns always fire together, as twin shots with a real gap between them.
  - A fire key pressed alone waits a moment for the other, so pressing both together always fires straight, never a stray diagonal first.
  - Shots only carry so far. The rifle pick-up carries them further and the bullets pick-up makes them fly faster, alongside boots for walking speed (up to 4 rifles and 4 bullets). Losing a life costs one of each.
  - The pick-ups you hold show along the bottom of the screen.
  - Removed, since the original never had them: the both-ways shot, the scattergun and the faster-fire powder, and the extra fire keys (Space, L, C).

## 0.4.1
- Tanaris Outlaws: diagonal fire reaches the window riflemen properly.
  - The diagonals are wider, about 48 degrees off straight up (were 37), and leave from the middle of the rifleman.
  - The whole open window is the target, riflemen stay out a little longer (shooting after 1.3 seconds, gone after 3.2), and the twin shots spread a little wider. A third of the street now lines up with a window rifleman at any moment, up from about a fifth.
  - Z / X / C fire up-left / up / up-right too, beside J / K / L and Space.
  - Stage 1 starts with a reminder of the diagonal keys.

## 0.4.0
- Tanaris Outlaws' town is much busier:
  - Four kinds of building, a general store, a saloon, an adobe house and a bank, in two versions each so the street doesn't repeat.
  - Ridged roofs have a lit west slope and a shaded east slope, with chimneys or skylights. Flat roofs have parapets and water barrels.
  - The walls facing the street have board siding, framed windows with sashes, and a door under a striped awning; the saloon has swinging doors.
  - Boardwalk porches have railings with balusters, capped posts, and barrels and crates left out.
  - Stairs come down from each porch into the street, with a shadow along the porch edge.
  - Along the street stand hitching posts, water troughs, crate and barrel stacks, a wagon wheel and sign posts, kept clear of the stairs. A tumbleweed rolls across now and then.
- The far side of the street is drawn mirrored, so every building is stored once; the sprite sheet is now 512x512.

## 0.3.1
- A CRT look over the game screen: scanlines (a dark line under every row of NES pixels) and a vignette that darkens the picture toward the edges and rounds off the corners like a picture tube. It's on (soft) by default; `/pixel crt strong` deepens it and `/pixel crt off` removes it.

## 0.3.0
- The art is redone under real NES rules, so it looks like a cartridge game rather than a cheap handheld:
  - NES palette colors only, matched to how old cartridges look on screen.
  - At most 3 colors per sprite (4 for the hero and the chief) and 4 per background tile.
  - One pixel size everywhere: the chief is no longer drawn small and doubled.
  - No automatic edge shading; every sprite is drawn by hand.
- Tanaris Outlaws characters are back to arcade gunslinger size, 16x24, with black linework: the red-haired dwarf seen from behind, masked bandits in green, goblin bombers, window riflemen, and a 32x33 ogre chief.
- The buildings have shingle-patterned roofs, a wall strip with windows, boardwalk porches with posts and steps, and a black shadow on the dirt. The street is one brown with a few dark pebbles.
- Fel Drift's fighters are drawn fresh at each of their 16 headings from the fighter's outline, so every angle stays clean instead of breaking up.

## 0.2.0
- All the art redrawn closer to 16-bit: 24x32 characters with shading and outlines, a bigger ogre chief, and a 512x256 sprite sheet.
- **Fel Drift**: the gryphon is replaced by a fighter in your faction's colors, picked from your character. The Alliance fighter is blue and gold with a gold shield and crown; the Horde fighter is red and black with crossed axes. Each carries its own crest, not the faction emblem. `/pixel faction auto|horde|alliance` picks one yourself.
- **Tanaris Outlaws** reworked:
  - Every shot is a pair of twin bullets. Up-left and up-right together fire both ways at once, and the new scattergun pickup fans every shot three ways.
  - The desert is now a town: buildings line both sides of a dirt street, bandits step out of the alleys between them, and riflemen lean out of windows to shoot (200 points each).
  - New characters: the rifleman, bandits that stop and draw, goblin bombers, window riflemen and the ogre chief.

## 0.1.0
- First release: the Pixelwright arcade with two original NES-style games.
  - **Fel Drift**: a gryphon rider breaking fel rocks in the Twisting Nether, with a raiding fel imp, blink, waves and extra lives.
  - **Tanaris Outlaws**: a dwarven rifleman marching through the desert, firing three ways at bandits and bomb-throwing goblins, with power-ups and an ogre chief at the end of every stage.
- The arcade takes the keyboard only while you play, and gives it back on pause, on closing and in combat.
- Five best scores per game, chiptune sound effects, `/pixel` commands.
