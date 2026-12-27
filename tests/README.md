# API and combat audit — 2026-10-23

## Shared minimap libraries — 2026-12-23

EasyDisenchant previously embedded incomplete implementations of LibDataBroker
and LibDBIcon under upstream library identities. This could prevent real
LibDataBroker from initializing and cause EasyVault (or another addon embedding
LibDBIcon) to fail if EasyDisenchant loaded first. The embedded dependencies now
use the same unmodified source revisions as EasyVault, including CallbackHandler.
See [Libs/UPSTREAM.md](../Libs/UPSTREAM.md) for source and licensing details.

With Lua 5.1 or newer and an EasyVault checkout in the sibling directory, run:

```sh
lua tests/library_load_order.lua disenchant-first ../EasyVault
lua tests/library_load_order.lua vault-first ../EasyVault
lua tests/library_load_order.lua disenchant-only
```

Each command runs in a fresh process, loads the real Lua files in both TOCs and
fires ADDON_LOADED and PLAYER_LOGIN. It checks the standard callback API, both
minimap icons, position persistence, icon updates, the weekly rewards window,
EasyDisenchant's main and blacklist launchers, and hide/show/reset controls.
These mocks do not reproduce the real client's frame layout or secure execution.
Before release, verify both addons together in Retail (also test with a broker
display or minimap addon), and verify EasyDisenchant alone in Forever.

## Pricing and settings — 2026-11-25

Run `lua tests/pricing.lua` for optional provider discovery, separate source
settings, full item-link handling, automatic fallback, missing/invalid/secret
values, bound items, saved button settings and combat deferral.
Run `lua tests/ui.lua` for complete UI/settings construction with mock frames,
populated and empty prices, column visibility and resizing after combat.
It also checks that selecting/scrolling reuses cached prices and a bag refresh
invalidates them, and that the main frame is clamped to the screen.

In-game checks: try no price addons, each addon alone, and both together; compare
prices with their own tooltips. Test old items, bound items and unavailable DE
data on both clients. Hover both columns, select their sources, turn each column
off, and use `/sde refresh` after an AH scan. Verify `/sde button`, `button show`
and `button hide` agree with Settings and survive reload. Repeat the settings
changes in combat. These tests do not replace visual QA or real-provider tests.

## Forever follow-up — 2026-11-10

Run `lua tests/forever.lua` to verify Camelot detection, a Disenchant-only menu,
unsupported saved-action migration, and unchanged Retail action availability.
The test deliberately exposes all spell names on both clients: spell metadata
alone must not enable Milling or Prospecting on Forever.

Client detection uses Blizzard's `WOW_PROJECT_CAMELOT` constant, defined in
[Forever ProjectConstants.lua](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ProjectConstants/Camelot/ProjectConstants.lua).

## Retail audit

Reviewed against Blizzard Retail UI source 12.1.5 (70529):

- [Secure action buttons](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua)
- [State drivers](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua)
- [Item APIs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)
- [Tooltip APIs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoDocumentation.lua)
- [Escape handling](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua)

The addon uses bag item metadata and fixed profession spell names, rather than
restricted unit health, aura or cooldown values. No removed API was identified
on its active paths. Legacy spell/equipment fallbacks are conditional; the old
dropdown helpers are unused. Tooltip text is now checked before pattern matching.
`SecretArguments` in API documentation describes accepted inputs, not a guarantee
that every return value is secret.

Fixed stale secure targets after combat, list/target divergence during combat,
unguarded window operations, macro bypass of the mouse-only combat overlay,
Escape hiding a protected parent, the hidden profession button's dead OnUpdate,
and the blacklist count's anchor to a not-yet-created close button.

## Automated check

From the repository root, run `lua tests/combat.lua` using Lua 5.1. It exercises
the real configuration helpers and state-handler snippet with mocked WoW APIs.
It covers disarming, re-arming with new slots, combat refresh deferral, window
guards, optional secret tooltip text, and profession show/hide hooks.

These tests cannot reproduce Blizzard's secure execution or secret-value engine.
They do not prove the addon is taint-free alongside other addons.

## In-game validation still required

1. Open SDE, select an expendable item, enter combat, and change bag contents.
   The displayed list should remain frozen and neither row clicks nor the macro
   should cast. After combat, verify the refreshed row and target agree.
2. During combat try `/sde`, `/sde resetpos`, the close button, Escape, and dragging.
   Repeat Escape and normal open/close after combat.
3. Test with `ActionButtonUseKeyDown` both enabled and disabled.
4. Open and close Professions before and after loading SDE, including combat.
5. Test blacklist, equipment-set exclusions, settings and minimap toggles.
6. Repeat on Forever, first alone and then alongside the usual addon set; inspect
   Lua errors and a session taint log for blocked actions.

Other pre-existing limitations outside this API/combat fix: the selected-action
keybinding only displays a message (use the documented `/click` macro), and the
bag loop currently excludes Retail's separate reagent bag.


## Disenchant comparison and next item

`tests/ui.lua` also covers signed DE-minus-AH sorting, unknown data, visible
warning markers, actual secure-button observation callbacks and matched
`UNIT_SPELLCAST_SENT` / `UNIT_SPELLCAST_SUCCEEDED` plus bag GUID removal in either
event order. It verifies no advancement for cast failures, combat, missing
or unrelated casts, unavailable GUIDs, moved items, elapsed timeout or a
different manual selection. Reference contracts: Blizzard-generated
[UnitDocumentation (Forever)](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua)
and [ItemDocumentation (Forever)](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua),
also checked on the Retail live branch. In-game, confirm the spell sent event
occurs synchronously between secure pre/post click hooks and that bag GUID
disappearance follows the cast on both clients; the feature intentionally
does nothing on ambiguous events. Mock tests do not establish taint-free
secure execution or real data-provider coverage.
