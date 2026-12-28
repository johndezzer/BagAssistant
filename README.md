# Bag Assistant

For World of Warcraft Forever.

## Install these too

- **[Auctionator](https://www.curseforge.com/wow/addons/auctionator)**: the
  auction prices in the item tooltips and the order by price come from its
  scans. Without Auctionator only the vendor's prices are shown.

Bag Assistant still loads without it. Also used when installed: **[Auction
House Assistant](https://github.com/johndezzer/AuctionHouseAssistant)** (its auction prices for the order) and
**[Scrap](https://www.curseforge.com/wow/addons/scrap)** (what it will sell, and for how much).

## What it's for

Your bags fill up with things you can't price at a glance: is this stack
of cloth worth keeping, is that green worth more on the auction house than
at the vendor, what is all of it worth together? And the stuff you need is
mixed in with the stuff you don't. Bag Assistant adds up
what it is all worth, sorts the bags so the valuable things sit on top, and lets you see
your bank and guild bank from anywhere.

## How it helps

### What your things are worth

**The problem:** the game only shows a vendor price, and only when you
hover an item one at a time. You sell to the vendor what would have gone
for gold on the auction house, or the other way round.

**How it's solved:** hover an item for its prices, and the open bag adds
them up:

- **Auction price first.** The lowest price for one on the auction house in
  your last Auctionator scan, times the stack. When the auction house has
  none, the vendor's price.
- **How many you have:** the tooltip counts all the stacks in your bags, and in
  the bank as of your last visit.
- **A total** at the bottom of the bag, and what Scrap will sell your junk
  for.
- The slots themselves show no prices, only big icons. The game's own "Sell
  Price" line leaves the tooltip when Auctionator's Vendor line is there.

### Finding things in your bags

**The problem:** loot lands in whatever slot is free, so potions, herbs,
quest items and gray junk end up mixed together.

**How it's solved:** the bags show your items in sections, laid out again
when you open them and when loot comes in. Nothing is moved between slots,
so it works in combat too:

- **By kind.** Gear, then Use split into Potions, Scrolls and Food & Drink,
  then Crafting split by trade (Herbs, Cloth, Leather, Metal & Stone,
  Cooking, Elemental, Enchanting, Parts), then Recipes, Quest items and
  Scrap. Each section has its label and its colour.
- **By price inside each section,** the dearest for one first, all stacks
  of one item together, the full ones before the rest. A bolt stands right
  before its cloth, a bar before its ore.
- **One bag.** All your bags (the reagent bag too) in one window you can
  drag anywhere. It sits under other windows, so it never covers the
  auction house or a vendor.
- **Packed tight.** The sections follow one another with no gaps, then empty
  slots to the end of the row.
- **Tabs** under the search show one kind of item: Gear, Use, Materials,
  Recipes, Reagents (what is in the reagent bag), Quest, Scrap or Other (and Shards on
  a warlock). A search
  looks through the whole bag.
- The sections can be turned off: the game's own order.

### The bank, from anywhere

**The problem:** you're out in the world and can't remember whether those
twenty Silk Cloth are in your bank or in the guild bank.

**How it's solved:** icons beside the bag:

- **Bank** and **Guild bank:** what was there on your last visit, priced,
  in the game's own order.
- **All:** bag, bank and guild bank together, the same item in one cell,
  sorted by section and price.

### Sending mail to an alt

**The problem:** sending a stack of ore to an alt means dragging stacks
into the letter one by one.

**How it's solved:** with the mailbox open, **Ctrl-click** an item in your
bags and it goes into the first free slot of the letter. **Max** under the
attachments adds every other stack of the items already attached, until
the slots are full. Bound items are skipped.

### Turning it off

**The addon is on**: a tick in Esc > Options > AddOns > Bag Assistant:
untick it and the bags are the game's own again at once, no reload.

## Thanks

**[Auctionator](https://www.curseforge.com/wow/addons/auctionator)** by **plusmouse** and **Borjamacare**: the auction prices.
Thank you!
