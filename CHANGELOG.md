# EasyDisenchant Changelog
All notable changes to this project will be documented in this file.

## Version 1.0.20

- Sort by signed estimated DE minus AH value, treating unavailable estimates as unknown and retaining original sorting.
- Mark valuable and equipment-set items, with an editable AH warning threshold and tooltip explanations.
- Optional next-item selection only after the observed secure click, matching successful Disenchant cast and confirmed target GUID removal; no automated casts or blind advancement.
- Add Lua 5.1 mock regressions for price comparison, warnings and fail-closed selection.

## Version 1.0.19

- Target Retail 12.1.7 (interface 120107); validated with mock regression tests, not in-game.
- Replace incompatible embedded library imitations with matching upstream LibStub, CallbackHandler, LibDataBroker and LibDBIcon sources.
- Verify both EasyDisenchant/EasyVault load orders and standalone loading in mock regression tests; include upstream license notices and the LDB tools-used relationship.
- Include the existing repository license and exclude development tests from the runtime package.

## Version 1.0.18 (25/11/2026)

- Reuse cached prices while selecting and scrolling, and keep the expanded window within the screen
- Added a saved Show professions button setting and `/sde button [show|hide]`
- Added optional AH Value and DE Value columns with independent source selection
- Added optional TSM (DBMarket/Destroy) and Auctionator price integrations, with per-value fallback in Automatic mode
- Show price sources in tooltips, unavailable values as a dash, and no AH estimate for bound items
- Added `/sde refresh` to refresh item and price data; defer layout and launcher changes during combat

## Version 1.0.17 (21/11/2026)

- Place the Forever profession launcher above the outer profession window to avoid overlapping its side tabs

## Version 1.0.16 (10/11/2026)

- Detect WoW: Forever using Blizzard's Camelot project constant
- Offer only Disenchant on Forever; keep Mill and Prospect available on Retail
- Reset unsupported saved action selections to Disenchant before creating the UI

## Version 1.0.15 (23/10/2026)

- Defer bag and main-window refreshes during combat, and rebuild secure item targets after combat
- Disable secure action buttons during combat, including calls through `/click`
- Guard window toggling, closing, dragging and position resets during combat
- Route Escape through an unprotected window proxy
- Skip secret tooltip text when detecting upgrade tracks
- Fix the hidden profession launcher by using profession-window show/hide hooks
- Anchor the blacklist count after creating its close button

## Version 1.0.14 (15/10/2026)

- Updated the addon interface version for WoW Retail 12.1.5 (`120105`)
- Retained WoW: Forever beta 1.60.1 (`16001`) compatibility

## Version 1.0.13 (02/10/2026)

- Raised the main window above normal HUD and unit frames
- Added WoW: Forever beta 1.60.1 (`16001`) to the supported client interfaces
- Removed legacy global item API calls from bag scanning and blacklist display in favor of the shared `C_Item` API
- Updated installation instructions for the Forever beta client

## Version 1.0.12 (23/09/2026)

- Added `/click EasyDisenchant_Action` access to the main action button
- Added a `Show minimap icon` checkbox under Settings > AddOns > EasyDisenchant
- Corrected the Addon Compartment tooltip for Shift-clicking to toggle the minimap icon

## Version 1.0.11 (12/08/2026)

- Updated the addon interface version for WoW Retail `120100`

## Version 1.0.10 (28/06/2026)

- Added an `Ignore gear set items` filter for disenchanting
- Fixed Blizzard gear set detection for current Retail equipment set APIs
- Refined the gear set filter checkbox sizing and alignment

## Version 1.0.9 (17/06/2026)

- Updated the addon interface version for WoW Retail `120007`

## Version 1.0.8 (15/05/2026)

- Added optional `Slot` and `Track` columns for disenchantable gear
- Improved list spacing and alignment for the new overview columns

## Version 1.0.7 (06/05/2026)

- Added support for disenchantable profession gear in bag detection

## Version 1.0.6 (22/04/2026)

- Updated the addon interface version for WoW Retail `120005`

## Version 1.0.5 (20/04/2026)

- Added a slimmer gold-styled scrollbar for the main list and blacklist window
- Added a subtle hover state to the custom scrollbars
- Fixed main-list scrolling so it can no longer scroll past the available items
- Clamped mouse-wheel scrolling in both scrollable lists
- Improved excluded-item feedback with filter-reason breakdowns
- Added clearer blacklist tooltips and a blacklist item counter

## Version 1.0.4 (19/04/2026)

- Fixed a protected-action warning caused by showing secure row buttons during item-list refresh

## Version 1.0.3 (18/04/2026)

- Fixed an additional protected-action warning caused by enabling or disabling secure action buttons during refresh

## Version 1.0.2 (18/04/2026)

- Fixed a protected-action warning caused by hiding rows containing secure action buttons
- Empty rows are now cleared visually instead of hidden during list refreshes

## Version 1.0.1 (15/04/2026)

- Fixed profession action buttons by using secure spell-on-item targeting
- Removed obsolete action-flow fallback code
- Removed obsolete vendor-price filter internals
- Updated documentation for the secure in-window `Use` flow

## Version 1.0.0 (07/04/2026)

- First public-ready release
- Added a compact main window for `Disenchant`, `Mill`, and `Prospect`
- Added action-aware filters and search
- Added row-level `Use` and blacklist controls
- Added blacklist management window with tooltips
- Added minimap and Addon Compartment integration
- Added keybindings under the `EasyDisenchant` category
- Added saved window positions and `/sde resetpos`
- Added scroll support for the main list and blacklist
- Refined layout, footer, headers, and item-row alignment
- Improved Retail `120001` compatibility
