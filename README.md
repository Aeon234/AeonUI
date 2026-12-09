<div align="center">

<img src="AeonUI/Media/Textures/Logo.png" width="160" alt="AeonUI logo">

# AeonUI

**One interface for Retail and WoW: Forever.**

[![Release](https://img.shields.io/github/v/release/Aeon234/AeonUI?include_prereleases&label=Release&color=00a3e3)](https://github.com/Aeon234/AeonUI/releases)
[![Package and release](https://github.com/Aeon234/AeonUI/actions/workflows/release.yml/badge.svg)](https://github.com/Aeon234/AeonUI/actions/workflows/release.yml)

AeonUI is a modular World of Warcraft UI suite: unit frames, group frames, cast bars, maps, tooltip and quality-of-life features, from one codebase for both clients. It is built for personal use and shared as it is.

**Unit Frames · Group Frames · Cast Bars · Maps · Tooltip · Quality of Life**

</div>

## Features

### Unit Frames

- Player, target, target of target, pet, focus and boss frames, built on oUF.
- Party and raid frames.
- Cast bars, buff and debuff bars, and target auras.
- A swing timer for main hand, off hand and ranged weapons (Forever).
- Frames that fade by combat and target state.

### Maps

- Minimap.
- World map additions, with unexplored areas grayed out.

### Tooltip

- Tooltip additions, with an item upgrade line on Retail.

### Quality of Life

- Short key labels and hidden macro names on action buttons.
- Screen text, sound alerts, reminders and notifications.
- A cursor ring with a global cooldown swipe.
- A merchant item grid.
- A raid markers bar and a focus shortcut.
- Raider.IO, Warcraft Logs and Guild Invite entries in unit menus.
- A sparkle on quest items.
- Delete Cheapest Item and a flight point reminder (Forever).

### Character and Journal

- A character panel (Forever).
- Traveler's Log additions (Retail).

### Settings and Layout

- A settings window in the game's own style, with search, loaded only when it is opened.
- Profiles: create, copy, delete, reset, import and export, and a profile per specialization on Retail.
- Layout templates for Tank/DPS and Healer.
- An edit mode of its own: drag frames with snapping, or type their positions as numbers.
- A layout authored at 2560×1440 that keeps its proportions at other heights, with borders on whole pixels.
- Line and art borders, drop shadows, and media shared through LibSharedMedia.
- A feature that is off costs nothing: it registers no events and creates no frames.

## Addons

| Addon                 | Clients | Holds                                                                    |
| --------------------- | ------- | ------------------------------------------------------------------------ |
| `AeonUI`              | Both    | The base: core services, profiles, media, borders and shadows, edit mode |
| `AeonUI_Options`      | Both    | The settings window, loaded on demand                                    |
| `AeonUI_UnitFrames`   | Both    | Unit frames, group frames, cast bars, auras, swing timer                 |
| `AeonUI_Maps`         | Both    | Minimap and world map                                                    |
| `AeonUI_MapData`      | Forever | Map data, loaded on demand                                               |
| `AeonUI_Tooltip`      | Both    | Tooltip                                                                  |
| `AeonUI_QoL`          | Both    | Quality-of-life features                                                 |
| `AeonUI_TravelersLog` | Retail  | Traveler's Log additions                                                 |
| `AeonUI_Character`    | Forever | Character panel                                                          |

Only `AeonUI` exists so far.

## Roadmap

- [ ] Base: core services, profile store, media, borders and shadows (in progress)
- [ ] Unit-frame core: player, target, target of target, their cast bars, fading
- [ ] Edit mode
- [ ] Settings window and profiles
- [ ] The remaining single-unit frames and bars
- [ ] Group frames
- [ ] Maps and Tooltip
- [ ] Quality of Life and Character

## Download

Releases are published on [GitHub](https://github.com/Aeon234/AeonUI/releases) only. Download the latest zip and extract its folders into `Interface\AddOns` under `_retail_` or `_forever_`.

## Bug Reports

Report a bug on the [issue tracker](https://github.com/Aeon234/AeonUI/issues). Include the complete error text; `/console scriptErrors 1` shows Lua errors in game.
