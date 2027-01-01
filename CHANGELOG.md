# Changelog

## 0.6.0

- Item tooltips: the table of prices is always as wide as the tooltip; beside a long text it ended halfway.
- Item tooltips: in a wide table of prices the names and the prices share the width in halves; all the room went to the names.
- Options: a new look: a round icon by the name, a deep blue ground, bronze frames, a thin line under the name, white words on the buttons and small square ticks.
- Bags and bank let a little of the world through, as Damage Assistant's.
- Bags and bank: the same new look: a deep blue ground in a double frame of bronze and gold, a round icon and a large gold name on top, a small square close button, tabs with a gold line under the open one, quieter colours round the sections. With the addon turned off the bags are the game's own again.
- All in one: how many of an item lie in the bags, the bank and the guild bank stands in the small table of its tooltip, with the prices, not in a line under everything else.
- The bag window, the bank tabs too, is never shorter than the four icons at its side.
- The reagent bag never opens as a window of its own: its slot in the bag bar opens the backpack on the Reagents tab; a second click shuts it.
- 10 slots in a row, the window as wide as they are, its tabs equally wide; the slots and the icons at the bag's side as big as the game's own.
- The icons at the bag's side and the Bank, Guild bank and All in one windows lie in the bag's own layer: a window over the bag (Dungeon Journal, with "Bags over other windows" on) covers them too, they no longer show through it.
- Bags in one stands right under the bag, before the bank, with your money at the bottom right.
- The Bank, Guild bank and All in one windows can be dragged by their title, in combat too; the bag moves with them.
- No Total in the bag, the bank and the guild bank any more. Scrap's sum and your money stay.
- A Recipes tab in the bag, after Materials: recipes no longer lie in Other.
- A Reagents tab in the bag: all that is in the reagent bag, and its empty slots. Shown only with a reagent bag on.
- Soul shards are always on the Shards tab, with the soul bag's empty slots, also with the soul bag in the reagent bag's slot; no Reagents tab then.
- After the items, faint empty slots to the end of the row (a row of them when it is full).
- Slots look the same in every window: the Bank, Guild bank, Bags in one and All in one draw items and empty slots as the bag does. In Bags in one and All in one each section's last row is filled up with empty slots.
- The bags are laid out in combat too: new loot no longer waits for the fight to end.
- The Bank tab's slots count as bag slots for other addons: Recipe Assistant's tooltips work there.

- Nothing of ours runs every frame with the bags open: the reagent bag's buttons are kept level with the backpack when it is shown, raised, clicked or laid out again; the tabs and bank view follow the backpack when its strata changes.

- Inside each section the items go by the price for one, no longer by the whole stack's: looting more of an item does not move it. All stacks of one item stand together, the full ones first. A bolt stands right before its cloth, a bar before its ore, a cured hide before its hide. In All in one too.

- Prices by the auction: under each item the stack at the lowest auction price for one (Auctionator's last scan), light blue; the vendor's price, white, only when the auction has none. The Total and the order inside each section go by it too, in the bag and in the Bank, Guild bank and All tabs. The Scrap sum stays the vendor's.

- Item tooltips: how many you have stands at the right of the item's name: x5 for your bags, bank x20 after it, in grey.
- The game's own "Sell Price" line is gone from item tooltips: the stack's price is under the item in the bag. It comes back when Bag Assistant is turned off.
- "Bag Assistant on" tick at the top of its options: untick it and the addon stops right away, no reload: the bags are the game's own again (no prices, tabs, sorting, Max button), and it stays in the options to be ticked on again. "Bags by price" now lays the open bags out again at once too.
- The bags lie under every window now, the auction house's among them, however late they were opened: one layer lower than the game's windows. Their tabs (Bag, Bank, Guild bank, All, Comp) and the bank view sit just over them, under any window. The bag's own buttons under the bank view take no click.
- Use split into sections of their own, each with its label and colour: Potions (potions, elixirs, flasks), Scrolls, Food & Drink, then Use for the rest; by price inside each. In the bag and in All.
- Crafting split the same way, by the game's own kind of trade goods: Herbs, Cloth, Leather, Metal & Stone, Cooking, Elemental, Enchanting, Parts, then Crafting for the rest (reagents, crates, other goods).

## 0.5.0

- Bag Assistant is now its own addon, split out of John Dezzer's Adventurer Assistant.
- While the old addon is on, this one stays off and copies its settings. Turn the old one off and /reload.
- A Reset Bag Position button left of Clean Up Bags: the bags go back where the game puts them. The search box is a little narrower for it.
- The reagent bag opens with the backpack every time and opens again if the game shuts it alone: no more empty holes in the Crafting row.
- Comp (Compact), under All, ticked by default: the sections packed with no gaps, row after row, still by price inside each; each with its header and a border of its colour. All empty slots at the end, the soul bag's and the reagent bag's too.
- Rows only: the Cols layout and the Rows tick are gone. Quest items get no price strip under them. Empty soul shard, arrow and bullet bags fold to their header. The empty slots left at the bottom are a section of their own, Empty, with no price strip.
