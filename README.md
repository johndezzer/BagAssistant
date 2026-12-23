# Bag Assistant

For World of Warcraft Forever.

## Install these too

- **[Auctionator](https://www.curseforge.com/wow/addons/auctionator)**: the
  auction prices under the items, the Total and the order by price come
  from its scans. Without Auctionator only the vendor's prices are shown.

Bag Assistant still loads without it. Also used when installed: **[Auction
House Assistant](https://github.com/johndezzer/AuctionHouseAssistant)** (an arrow on items whose auction price is moving) and
**[Scrap](https://www.curseforge.com/wow/addons/scrap)** (what it will sell, in the bag's total).

## What it's for

Your bags fill up with things you can't price at a glance: is this stack
of cloth worth keeping, is that green worth more on the auction house than
at the vendor, what is all of it worth together? And the stuff you need is
mixed in with the stuff you don't. Bag Assistant puts a price on every
slot, sorts the bags so the valuable things sit on top, and lets you see
your bank and guild bank from anywhere.

## How it helps

### What your things are worth

**The problem:** the game only shows a vendor price, and only when you
hover an item one at a time. You sell to the vendor what would have gone
for gold on the auction house, or the other way round.

**How it's solved:** with the bags open, every slot has its stack's price
right under it:

- **Auction price first.** The lowest price for one on the auction house in
  your last Auctionator scan, times the stack, in light blue. When the
  auction house has none, the vendor's price, in white.
- **A total** at the bottom of the bag, and what Scrap will sell your junk
  for.
- **Price moves.** With Auction House Assistant, an arrow in the corner of
  an item whose auction price is going up or down.
- The game's own "Sell Price" line leaves the item tooltips, since the
  price is already under the item.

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
- **By price inside each section,** the most valuable stack first.
- **One bag.** All your bags (the reagent bag too) in one window you can
  drag anywhere. It sits under other windows, so it never covers the
  auction house or a vendor.
- **Comp** packs the sections tight, with no gaps between them, for when
  your bags are full.
- The sections can be turned off: the game's own order, and the prices stay.

### The bank, from anywhere

**The problem:** you're out in the world and can't remember whether those
twenty Silk Cloth are in your bank or in the guild bank.

**How it's solved:** tabs on the side of the bag:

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
