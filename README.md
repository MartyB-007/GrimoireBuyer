# Grimoire Buyer (WoW: Forever)

A lightweight World of Warcraft: Forever addon for Warlocks that checks which pet grimoires your demons have already learned, filters down to only the **highest-rank** unlearned grimoires for your current level, and lets you purchase them all in one click with a confirmation dialog.

## Features

- **Appears only at Demon Trainers**: Docks a compact panel next to the Demon Trainer merchant window and hides automatically at all other vendors.
- **Highest-rank only**: Checks your character level against each pet ability's rank chain and selects only the highest eligible rank (skipping intermediate ranks to save gold).
- **Automatic pet spellbook scanning**: Reads your active demon's spellbook and remembers learned spells per character across all 5 demons (`Imp`, `Voidwalker`, `Succubus`, `Incubus`, `Felhunter`). Summon each demon once so the addon knows what it has learned.
- **Live vendor pricing & bag checks**: Uses live merchant prices (including reputation discounts), skips grimoires already in your bags, and verifies gold and non-Soul-Bag free slots before buying.
- **1-click purchase with confirmation**: Lists every unlearned grimoire with its price, lets you uncheck any you want to skip, shows the total cost, and asks for confirmation before buying.

## Installation

1. Copy the `GrimoireBuyer` folder into your WoW: Forever AddOns directory:
   - `World of Warcraft/_forever_/Interface/AddOns/GrimoireBuyer`
2. Restart the game or type `/reload`.
3. Summon each of your demons once so Grimoire Buyer can record their learned abilities.
4. Talk to any Demon Trainer to open the Grimoire Buyer panel.
