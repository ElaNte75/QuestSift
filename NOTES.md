# QuestSift - notes

## How we work (user decision 2026-12-06)
- We work directly in the game folder: `_forever_/Interface/AddOns/QuestSift`. No other copies anywhere.
- Every change we like goes to GitHub right away, with a CHANGELOG.md line and these notes. GitHub may
  be ahead of the version we play: CHANGELOG.md shows what it has more.
- CurseForge publish only when the user says so (publish skill, "Addon Ship" tools on the Desktop).
- GitHub holds only the clean add-on: no debug code, no tools (the QuestSift_Debug add-on stays local).

## Next (decided 2026-12-06)
- Build the silent recorder (the local QuestLogger add-on: quests, quest givers, kills, drops) into the
  release, and gather the data from every player who has QuestSift with silent add-on messages between
  players. To discuss first: say so in the CurseForge description, an off switch, small messages, no
  character names.
- All debug stays in a separate add-on that runs only on the user's PC (QuestSift_Debug, maybe renamed
  "QuestSift Development"), joined through one "door" in the release.

## Open
- 0.1.5: tested outside the game only (add-on run with the real QuestieDB 1.1.14 data in a simulated game,
  2026-12-27); to see in game: place / look of the pickup message, the oval, the green tick.
- Arrow detour, possible weak spot: a quest with several objectives whose helper item is used up on one of
  them, others still open: the item counts as missing again and the arrow leads back to it.
- QuestLogger into the release: see Next.
- Quest progress in the list could lag behind the game (8/10 shown at 10/10). Fix in 0.1.3
  (Data/QuestState.lua); not yet confirmed on a real timed / escort quest.

## Decisions
- 2026-12-27 (0.1.5) Pickup message for helper items, 4 s, gold, under the arrow's place
  (Quests/HelperPickup.lua); not at login, not for a quest ready to hand in.
- 2026-12-27 (0.1.5) Green tick although the tooltip shows an open count: trusted when QuestieDB says the mob is no
  objective of that quest and the open line doesn't name the mob (Mobs/MobHelperItems.lua titleHeld).
- 2026-12-27 QuestieDB is read through GetLibQuestieDB (contract 6); the old global names only as fallback
  (Data/QuestieDBLink.lua). The game's 1.60.1.71619 needs no change (Interface 16001).
- CurseForge has 0.1.5 (uploaded 2026-12-27, was under review). Before writing CHANGELOG lines, check what is already released.
- Every fix is general: it works for every quest of that kind, never for one quest only (user, 2026-12-11/14).
- 2026-12-11 Arrow detour for missing helper items (every quest, not one): while a helper item
  (Questie requiredSourceItems, not an objective, not the giver's item) is missing and the quest isn't ready,
  the arrow points to the nearest spawn on this map of the mobs / objects / vendors that give it; hidden if
  only in another zone; back to the quest spot once held (UI/ArrowDetour.lua, QS.Missing,
  QuestieDB UiMapOfArea). Not yet tested in game.
- 2026-12-11 Same places shown on the world map as an oval per group (places within 150 yd join),
  our own drawing on the map canvas (the game's quest areas take no add-on points): thin line + light fill
  in the Options -> Map look; not on the minimap (user: one oval per group, minimap marks dropped)
  (UI/MapItemSpots.lua). Waiting for the user's look in game: position, zoom, look.
- 2026-12-11 Tooltip on the oval: quest title, 1. Here: get item - sources, 2. Then: objectives (game text) +
  special steps, 3. Hand it in to X; done = green tick. Hover only, clicks pass to the map. The shape need
  not be an oval (user): a free shape hugging the places is fine if it suits better.
- 2026-12-06 Mob needed by several quests: small number next to the "!" (from 2 up). The progress shown
  is the focused quest's, else the one highest in the list, else the tooltip's order
  (Mobs/MobLook.lua, Mobs/QuestMobMarker.lua, UI/Tracker.lua visibleOrder).
