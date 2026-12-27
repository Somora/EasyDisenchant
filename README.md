# EasyDisenchant

EasyDisenchant is a World of Warcraft addon for quickly disenchanting items from one compact window on Retail and WoW: Forever. Retail also supports `Mill` and `Prospect`.

## Client compatibility

- Retail: interface `120107` (12.1.7).
- WoW: Forever live: interface `16001` (1.60.1).
- Both clients use the same addon files and modern item APIs. Forever offers only `Disenchant`; Retail offers `Disenchant`, `Mill`, and `Prospect`. Your character must know the corresponding spell to perform an action.
- Unsupported saved actions are reset to `Disenchant` on loading, including settings copied from Retail to Forever.
- Forever compatibility has been checked against the client UI source and basic in-game UI testing. Full profession-action testing is still pending; client updates may require further changes.

## Features

- One window for `Disenchant`, plus `Mill` and `Prospect` on Retail
- Fast item list with search and action-specific filters
- `Rarity` and `Bind` filters for disenchanting
- Compact `Use` button per row for direct action
- Per-item blacklist button in the main list
- Separate blacklist management window
- Minimap button, with a visibility checkbox under Settings > AddOns > EasyDisenchant
- Addon Compartment support
- Keybindings under `EasyDisenchant`
- Combat lock overlay to prevent protected-action issues
- Action buttons and `/click` are disabled during combat; item targets refresh when combat ends
- Tooltips on items, blacklist entries, and column headers
- Secure action buttons for profession spell targeting
- Optional AH Value and DE Value columns with TSM and Auctionator integration
- Professions button visibility setting and slash command

## Commands

- `/sde`
- `/sde blacklist`
- `/sde minimap`
- `/sde resetpos`
- `/sde help`
- `/sde button` — toggle the professions button
- `/sde button show` / `/sde button hide` — explicitly show or hide it
- `/sde refresh` — rescan items and refresh price estimates

## Price estimates and button settings

Under Settings > AddOns > EasyDisenchant:

- `Show professions button` controls the launcher in the profession window. The preference is saved; `/sde` remains available when it is hidden.
- `Show AH Value column` and `Show DE Value column` control each column independently. The window expands as needed. DE Value appears only for Disenchant.
- AH and DE each have their own source selector: `Automatic`, `TSM`, or `Auctionator`.
- Automatic prefers TSM and falls back to Auctionator for each missing or unusable value. A fixed selection uses only that source.

TSM supplies `DBMarket` for AH Value and `Destroy` for DE Value. Destroy uses TSM's configured material price source. Auctionator supplies its stored auction price and its disenchant estimate through its API. These sources have different meanings and update schedules; hover a price to see its source and full copper precision.

Values are per item, before auction fees, and are estimates rather than guaranteed sale prices or disenchant yields. Bound items have no AH Value. Missing data is shown as `—`, never treated as a zero-value item. No external addon is required for normal SDE use.

Prices refresh when opening or refreshing the list; use `/sde refresh` after updating the price addon's data. Changes to the button or column layout made during combat apply after combat ends.

These integrations target SDE's supported Retail and Forever clients, not every Classic version. Install a compatible build of the chosen price addon. Disenchant estimates may be unavailable for old items or Forever even when auction prices exist; SDE does not invent yields or substitute Retail disenchant tables for Forever.

## Disenchant comparison and convenience

The **Sort** button switches between the original quality/item-level order and highest estimated **DE minus AH** value. Both estimates must exist; unavailable, bound and restricted prices are unknown and appear after comparable items. A negative difference suggests the estimated auction value is higher; zero is a known tie. Tooltips show the source of each estimate, their signed difference and the before-fees limitation. A difference is not a guaranteed profit or disenchant yield.

Items marked **!** deserve another look: equipment-set items, epic-or-higher items, items above an editable AH value threshold (100 gold by default) and items whose estimated AH value exceeds DE value. A selected item's reason appears beside the action button, and row/action tooltips repeat it. Warnings are informational, optionally disabled in Settings; an unknown price does not mean safe or worthless.

**Auto-select next** is opt-in and only for Disenchant. The addon observes your actual secure action click, the synchronous player spell-sent event and the matching successful cast, then requires a bag update proving the original item's unique GUID is absent before selecting another still-eligible item. A moved item, unknown GUID, interrupted or failed cast, changed selection, missing or unmatched event, timeout or combat does not advance. The next item is only selected, never clicked or cast automatically. Without confirmation, losing a selected item does not silently arm a replacement. Milling and Prospecting are unchanged.

## Action macro

The main action button can be clicked from a macro:

```text
/click EasyDisenchant_Action
```

Select an item and action in the EasyDisenchant window first. Each macro activation uses the current selection, just like clicking the main action button; it does not process all items automatically.

## Keybindings

EasyDisenchant registers these bindings in WoW's Key Bindings UI:

- `Toggle Window`
- `Toggle Blacklist`
- `Use Selected Action`
- `Toggle All Windows`

Note: profession spell-on-item actions are performed through the secure in-window `Use` buttons. This keeps disenchanting, milling, and prospecting safe from accidental item use or equip attempts.

## Notes

- `Rarity`, `Bind`, and `Item level` are only shown for `Disenchant`
- White and gray items are hidden from excluded results for disenchanting
- Use the row-level `Use` button or the main action button to perform the selected profession action
- The minimap button supports:
  - Left-click: toggle main window
  - Right-click: toggle blacklist
  - Shift-click: reset minimap button position
- Under Settings > AddOns > EasyDisenchant, uncheck `Show minimap icon` to hide it immediately. The preference is saved between sessions.
- Shift-click the EasyDisenchant entry in the Addon Compartment to toggle the minimap icon, or use `/sde minimap` to restore it.

## Installation

1. Place the addon in:
   `World of Warcraft\_retail_\Interface\AddOns\EasyDisenchant\`
2. Make sure the `.toc` file is directly inside the `EasyDisenchant` folder
3. Restart WoW or reload the UI

For WoW: Forever live, place the addon in `World of Warcraft\_forever_\Interface\AddOns\EasyDisenchant\`. Restart the client after first installing the addon.

## Version

Addon version: `1.0.20`
