# QuestSift changelog

## 0.1.5

- The arrow first leads you to an item the quest needs but you don't have yet (e.g. "The Sacred Flame": first the dryads that carry the empty Etched Phial, then the moonwell). It points at the nearest place on your map where the item drops, is found or sold; once the item is in your bags it goes back to the quest's own spot. If the item is only found in another zone, the arrow stays hidden (the quest box says where)
- The world map shows an oval around the places where you get that missing item (one oval per group of places close together), with a thin line and a light fill in the colour chosen for the quest areas; it goes away once you have it
- Point at that oval for the quest's steps: 1. here, get the item (and who drops it), 2. the quest's objectives, 3. who to hand it in to; done steps green with a tick
- A message on the screen for 4 seconds when you pick up an item a quest needs but doesn't count (e.g. "Got Etched Phial")
- Once you hold that item, the mobs that drop it show the green tick also when their tooltip still shows the quest's own count (0/1)
- A mob that gives such an item and also counts for another quest shows only the other quest's progress once you hold the item
- Ready for the coming QuestieDB versions (reads it the new, official way)

## 0.1.4

- A mob that several of your quests need shows a small number next to its "!" (2, 3...). The progress next to the mark (e.g. 3/10) is the focused quest's; without a focus, the one highest in your list

## 0.1.3

- Special quests in a card: class quests (your class colour), timed quests (with a countdown, red in the last minute) and escort quests, each with its own header
- Failed quests turn red and say so, with the game's "quest failed" sound
- Timed and escort quests take the focus by themselves when they start
- Quest progress now matches the game's quest log exactly (it could lag behind before)
- "/qs demo" shows sample special quests, to see how the cards look
- A quest mob loses its mark once what the quest wants from it is done, also when its tooltip shows no count (e.g. Theramore Marine after 10/10 Theramore Medal)
- Helper items (an item a quest needs that is not one of its counted objectives, e.g. the Fresh Zhevra Carcass for "Ishamuhale"): once you hold it, the mobs that drop it show a green tick instead of the "!", the quest takes the focus, gets the item's use button and, if the item runs out after a while, a "TIMED QUEST" card counting down its time
- The use button next to a quest shows only while you hold the item
- A new class quest is always tracked: if the game doesn't take the tracking the first time, it is tried again (before, such a quest could stay out of the list)
- The folded list (in a city, on a flight, while dead) opens by itself when a quest gets a new card - a class quest you just took, a timed or escort quest that starts, a quest that failed
- With a special quest (class, timed, escort) the folded list also opens once when you log in or reload, land, come into a city or come back to life
- After a flight the list opens as soon as you land (outside a city), even when it has no quests to show there
- The "Hide dungeon quests" button (skull) now also hides those quests' markers on the world map while you are outside the dungeon
- Dungeon quests are now recognised from Questie's database too (the game on some servers doesn't mark them), so the "Hide dungeon quests" button really hides them
- The list now takes every quest in your quest log, not only the ones the game tracks (the game tracks 25 at most, so newer quests never reached the list); the filters decide what shows
- Shift-click on a quest hides it from the list (remembered); tick it again in the game's quest log to bring it back
- Pin several quests: a click on a quest's round icon pins / unpins it; pinned quests stay on top of the list, nearest first, and the arrow follows the nearest pinned one
- No extra strip of background under the list when the last quest has a card

## 0.1.2 (2026-11-23)

- QuestieDB support: bag marks, step-by-step quest info, helper items shown on mobs
- New menu layout
- Party: blue mark on mobs that only your party members still need

