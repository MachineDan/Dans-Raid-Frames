<p align="center">
  <img src="media/dans-raid-frames-logo.webp" alt="Dan's Raid Frames logo" width="320">
</p>

# Dan's Raid Frames

Quick controls for Blizzard's party and raid frames: resize, rearrange and move them without opening Edit Mode.

Dan's Raid Frames doesn't replace the default frames. It gives you one place to set up Blizzard's own party and raid frames, and lets you move and resize them straight from the frames.

## Features

- **One options panel** for both party and raid frames, each with its own settings:
  orientation, sort order, aura layout, border, width, height, opacity, and big defensive, buff and icon sizes.
- **Live preview:** frames resize on screen while you drag a slider, and a 1:1 preview shows the result.
- **Move and resize from the frames:** right-click a party or raid frame and choose **Unlock Frames**.
  An outline shows the frames on screen. Drag it to move, drag its corner to resize.
- **Stock-sized party frame:** like Blizzard's, it's as big as your group (2 players take the room of 2).
- **Show when solo:** optionally keep your own frame up while you're not in a group.
- **Works with Edit Mode:** settings and positions are saved into your active Edit Mode layout,
  so Edit Mode and Dan's Raid Frames always agree.
- **Icons that scale with your frames:** buff and debuff icons keep their size relative to the frame,
  so bigger frames get bigger icons.
- **Missing class buff marker:** Blizzard's frames hide long class buffs like Fortitude, so anyone
  missing yours (Priest, Mage, Druid, Paladin) gets that buff's icon with a red border. Hidden in combat.
- **Ask for mana** (off by default): double-click your own frame in a group while low on mana and it
  tells the group how much you have left (below a threshold you set, 20% by default). Inside dungeons the game
  hides your mana from addons, so it just says "I need mana!". Replaces the separate Dan's Need Mana addon.
- **Shortcut to Blizzard's Raid Frame options** (power bars, class colors, debuffs, health text…),
  so those aren't duplicated.

## Installation

1. Download **`DansRaidFrames-x.y.z.zip`** from the [latest release](https://github.com/MachineDan/Dans-Raid-Frames/releases/latest)
   (not the "Source code" downloads, and not **Code → Download ZIP**).
2. Open the zip and drag the **`DansRaidFrames`** folder inside it into your AddOns folder, for example
   `World of Warcraft\_retail_\Interface\AddOns\`. You should end up with `AddOns\DansRaidFrames\DansRaidFrames.toc`.
3. Restart the game or type `/reload`.

Or install it through the CurseForge app, which does all of this for you.

## Usage

Open the options with `/drf`, from **Esc → Options → AddOns → Dan's Raid Frames**,
or by left-clicking the addon in the minimap's addon menu.

### Moving and resizing frames

1. Right-click any party or raid frame and choose **Unlock Frames**.
2. Drag the outline to move the frames, or drag its bottom-right corner to resize them.
3. Right-click the outline to lock them again.

Frames lock automatically when you enter combat.
While solo, turn on **Show When Solo** (Party Frames page, or `/drf solo`) and right-click your frame, or use `/drf unlock`.

### Slash commands

| Command | What it does |
| --- | --- |
| `/drf` | Open the options |
| `/drf unlock [party\|raid]` | Unlock frames to move them (same as the right-click menu) |
| `/drf lock` | Lock the frames again |
| `/drf on` / `off` / `toggle` | Show raid-style frames in groups |
| `/drf solo` | Show your party frame while not in a group (toggle) |
| `/drf mana [on\|off\|<percent>\|test]` | Ask-for-mana option: turn it on or off, set the threshold, or show what it would send |
| `/drf width <n>` / `height <n>` / `size <w> <h>` | Frame size, for the Party or Raid page you used last |
| `/drf reset` | Reset that page's settings to defaults |
| `/drf resetpos` | Put the frames back in their default spot (with Edit Mode, use its **Reset Position**) |
| `/drf help` | List all commands in chat |

## Good to know

- **Edit Mode layouts:** changes are saved into the Edit Mode layout you have selected.
  Blizzard's preset layouts (Modern, Classic) can't be edited, so if one of them is active,
  the addon creates its own layout, `DansRaidFrames`, and switches to it.
- **Display options** like power bars, class colors and debuffs stay in Blizzard's
  **Options → Gameplay → Interface → Raid Frames**. The addon's options page has a button that opens it.
- **Taint-safe by design:** the addon only uses plain frame methods (size, position, visibility)
  on Blizzard's frames and saves through the game's Edit Mode API instead of Edit Mode's own code,
  to avoid "action blocked" errors in combat.

## Compatibility

Developed and tested on the WoW **1.60** client.
The `.toc` also lists Classic Era (1.15), Mists of Pandaria Classic (5.5) and Retail (12.1),
which haven't been tested yet.

## License

[MIT](LICENSE)
