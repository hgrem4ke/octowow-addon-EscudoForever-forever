# Priest Shield Forever — OctoWoW Forever

Two curved shield bars for priests: you on the left, your targeted ally on the right. An adaptation of ZanoX's Priest Shield Forever 1.0.0.

**Target client:** OctoWoW Forever (interface 16001).

**Status (1.0.0-octowow.3):** the full curve, the number and the removal on break were checked in game on yourself, and the ally bar on a grouped player. The estimated drain was confirmed in game: the curve goes down on each absorbed hit.

## How it works

Going by the public code of an OctoWoW gateway, the client receives the shield buff but no absorb amount. It is not confirmed that the official client uses that code. By default (`source octo`):

- the curve disappears with the buff. Each absorbed hit lowers it by an **estimate**: the size of a recent hit taken without shield (the client keeps the real amounts secret);
- the number is the **capacity of the shield's rank** (`max 942`), **not what is left**. It is read from the spell tooltip, with vanilla values as a fallback. Healing power is not added;
- the pale line is the client's own shield duration;
- the optional purple line estimates Weakened Soul (15 s);
- another priest's shield is drawn the same way.

The ally bar needs a party or raid and a friendly target.

## Commands

| Command | Effect |
| --- | --- |
| `/efshield` or `/escudo` | Settings |
| `/efshield move` / `lock` | Move / lock the bars |
| `/efshield test` | 15 s preview |
| `/efshield estimate off` / `on` | Keep the curve full / estimated drain |
| `/efshield max 500` / `max auto` | Fix the capacity / read it from the tooltip again |
| `/efshield source octo` / `native` | OctoWoW display / original display with the client's absorb values |
| `/efshield diag` | Print what the client answers |

## Installation

1. On GitHub, use **Code → Download ZIP** and unzip it.
2. Copy the `EscudoForever` folder into `_forever_\Interface\AddOns` inside your game folder.
3. Restart the game completely (a `/reload` is not enough for new files).

## Testing (a priest is needed)

The step-by-step guide is in [EscudoForever/LISEZMOI.md](EscudoForever/LISEZMOI.md) (French). In short: shield yourself and an ally, in and out of combat, run `/efshield diag` each time, and send screenshots plus any Lua error (`/console scriptErrors 1`).

## Changes from the original

See [EscudoForever/CHANGELOG.md](EscudoForever/CHANGELOG.md). New file: `OctoShield.lua`. Cast tracking also accepts a bare recipient name, a missing realm and a different cast ID on success.

## Credits

ZanoX for Priest Shield Forever. Two legacy textures from Shield Aura Forever by Jason_Ecks and contributors (MIT).

## Licence

Original material: © 2026 ZanoX, all rights reserved ([LICENSE.txt](EscudoForever/LICENSE.txt)). Ask the author before sharing this version or making this repository public. Third-party notices: [THIRD_PARTY_NOTICES.txt](EscudoForever/THIRD_PARTY_NOTICES.txt).
