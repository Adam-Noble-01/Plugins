# Notes: WORKER__LandingCards__GraphicDesigner

Newest milestone first. Written by this WORKER only.

## Where Things Are

| What | Path |
|---|---|
| Master copy (the page reads these) | `MOD\UiIcons__GalleryCards\Card__<Id>__.svg` (renamed at M4 from the longer folder and `Card__ComponentEditor__` names; the 20-Series copies use the same file names) |
| 20-Series copy (byte-identical) | `D:\08__Cloud__Repo__AgentSkills__Private\09-vector-graphic-artist\10__SvgFiles__Converted\20__Outputs__New__OutputsAfter__20-Series\2026-12-10__ComponentEditorTools__GalleryCards\` |
| Generator (writes both copies) | `D:\08__Cloud__Repo__AgentSkills__Private\09-vector-graphic-artist\10__SvgFiles__Converted\01__ProductionFiles\Card__ComponentEditor__GalleryCards__.generator\gen.py` (`python gen.py [--only A,B]`), contact sheets by `sheet.py` there |
| Contact sheets | `MOD\95__DevReports\Na__ComponentEditorTools__DevReports__LandingCards__ContactSheet__NN__.png` |

## Style (decided at M1, 12:10)

The approved Object Library glyph family (`14__GoldStandards__ValeObjectLibrary__GaphicalGlyphs`, Adam's "Vale graphics:
linework, not solid"): navy `#172b3a` lines in three weights on the 1024 artboard (28 outlines, 20 frames, sashes and
leaves, 14 bars, courses and fine detail), opaque white fills inside every body so near parts hide far ones, solid navy
only on tiny ornaments (the keyhole). Front elevations, with an oblique or isometric view only where the object needs
depth to read (floor slab, beam, bracket, rooflight, component box). Every card's geometry box is fitted to about 760 of
1024 (long side) and centred; strokes never scale. No text, no transforms, no ids, under 4 KB each. Root:
`fill="none" stroke="#172b3a" stroke-width="28" stroke-linecap="round" stroke-linejoin="round"`, caps and joins also on
each element (lint's MuPDF rule).

## Sources per card (drawn from)

| Card | Drawn from |
|---|---|
| `All` | a cluster of three library families: 11_2401 Tuscan column, an 18_1 lounge armchair, a 19_ indoor plant |
| `Generic` | a SketchUp component box (the fallback for any category added later) |
| `Building__Window` | the Vale whitecard window standard, a 6 over 6 sash (no window component in the library yet) |
| `Building__Door` | ADR001 Internal Door w765 x h1985 (four panels, lever, architrave) |
| `Building__Wall` | 11_ masonry: stretcher bond with a stone coping (11_2201 pier family) |
| `Building__Floor` | a boarded floor slab (no floor component in the library yet) |
| `Building__Roof` | 13_2021 ChimneyPot Tall Type-01 pair on a stack, on a hipped tiled roof |
| `Building__Rooflight` | 13_6001 RoofLight Velux w550mm in a tiled slope |
| `Building__Staircase` | 16_0101 Staircase NewelPost Type-01 on a straight flight |
| `Building__Column` | 11_2401 CutStone Column TuscanOrder Rounded Type-01 |
| `Building__Beam` | a steel I-beam in oblique (no beam component in the library yet) |
| `Building__Ironmongery` | a lever on a long backplate with a keyhole (Vale's own scroll lever 20_1001 is kept for the Vale card) |
| `Building__Structural` | 13_7001 Roof Bracket Ogee Type-01, on a wall face |
| `Fixtures__KitchenFixtures` | 17_1021 KitchenAppliance RangeCooker (two ovens, knobs, two hob rings) |
| `Fixtures__BathroomFixtures` | 17_4025 Bathroom Sink FullPedestal, with a pillar mixer |
| `Fixtures__Heating` | 17_9001 Heating Boiler Combi, with its flue and pipes |
| `Fixtures__Electrical` | 17_8101 Electrical Isolator (rotary switch; a small bolt in the label window) |
| `Fixtures__Lighting` | 17_7001 Lighting WallLantern on its bracket |
| `Furniture__Lounge` | 18_1003 Lounge Sofa ScrollArm |
| `Furniture__DiningRoom` | 18_3012 Dining Table XFrame with two chairs of the 18_3001 arrangement |
| `Furniture__Bedroom` | 18_2113 Bedroom Bed Double (quilted headboard, pillows, pleated base) |
| `Furniture__Kitchen` | an island in side view with an 18_9403 CounterStool under the overhang and two pendants (no Kitchen furniture in the library yet) |
| `Furniture__Office` | 18_4111 HomeOffice Desk (drawer pedestal, laptop, lamp) |
| `Furniture__OutdoorLounge` | 18_9031 OutdoorLiving SunLounger |
| `Furniture__OutdoorDining` | 18_9002 OutdoorLiving Arrangement (round table, parasol, garden chairs) |
| `Furniture__Storage` | 18_1701 Sideboards ConsoleSide (fluted doors, drawer, lower shelf, lamp) |
| `Furniture__HomeBar` | 18_9401 BarFurniture AmericanPool table (the other two Home Bar items are stools, which the Kitchen card already shows) |
| `ValeGardenHouses__Columns` | 10_1001 Column Standard Inline (square, recessed panel, moulded cap and base) |
| `ValeGardenHouses__Ironmongery` | 20_1001 DoorHandle ScrollLever with its euro cylinder |
| `ValeGardenHouses__RainwaterGoods` | 40_1001 RainwaterGoods HopperA on its downpipe |
| `ValeGardenHouses__Finial` | 50_1001 Finial Ball |
| `ValeGardenHouses__Cresting` | 03_85 RidgeCresting Eichman (ring panels between ball-topped posts) |
| `ValeGardenHouses__Moulding` | 70_1001 DentilMoulding (ogee over dentils, end profile shown); the other five Moulding items are 46_ lantern bosses |
| `InteriorFurnishings__SoftFurnishings` | 19_4201 SoftFurnishing ScatterCushion, a pair |
| `InteriorFurnishings__Rugs` | a bordered rug with a medallion and fringes (no rug in the library yet) |
| `InteriorFurnishings__CurtainsAndBlinds` | dress curtains with tie-backs on a pole, a window behind (none in the library yet) |
| `InteriorFurnishings__Artwork` | 19_4701 Artwork Interior Framed relief (circle, triangle, lines) |
| `InteriorFurnishings__DecorAccessories` | 19_4101 DecorVase with olive branches |
| `InteriorFurnishings__IndoorPlants` | 19_4005 PottedPlant Interior (broad leaves on long stems, banded pot) |
| `Environment__Tree` | a broadleaf tree (no 3D tree in the library yet) |
| `Environment__Shrub` | a rounded shrub on the ground (none in the library yet) |
| `Environment__Hedge` | a clipped hedge (none in the library yet) |
| `Environment__Planting` | a planter of flowering plants (none in the library yet) |
| `Environment__SiteVegetation2D` | 09_0101 SiteVegetation Tree, the flat 2D conifer |
| `Environment__Landscape` | rolling ground with a path and a tree (none in the library yet) |
| `Environment__Paving` | random rectangular paving in perspective (none in the library yet) |
| `Environment__SiteBoundary` | 08_0021 SiteBoundary Fencing (spear-topped railings between posts) |
| `Environment__Vehicle` | a car in side elevation (none in the library yet) |
| `Environment__People` | two standing scale figures, after the 20 people in the 2D set |
| `Environment__Vegetation` | a leafy sprig, the catch-all (none in the library yet) |
| `Environment__SceneContext` | context buildings: a gabled house and a taller block (none in the library yet) |
| `TextAndNotes__ModelNotes` | 90_9901 Note: a note callout with its leader |
| `Unclassified` | an open box: the 34 components with no category, several named ToSort |

## Data seen in the library cache (for the MANAGER, 12:12)

Counts by the cache's own category and type (`%TEMP%\Na__ComponentEditorTools__LibraryCache\...LibraryCache__.json`):
- the data says `Furniture | Home Office` (5 components) where the taxonomy and the card id say `Office`;
- one stray `Interior Decor | Bathroom Fixtures` (a category not in the taxonomy);
- 34 components with no category (the `Unclassified` card), 1 `Building` with no type;
- types with no components today: Building Window, Door, Wall, Floor, Beam, Ironmongery; Furniture Kitchen; Interior
  Rugs, Curtains & Blinds; Environment Tree, Shrub, Hedge, Planting, Landscape, Paving, Vehicle, Vegetation, Scene
  Context. Their cards are drawn anyway (contract), in case the page shows empty types.
- The thumbnails are not beside the `.skp` files (contract section 1): they are in the gallery cache's `thumbnails`
  folder, by file stem.

## Released, 12:45

The MANAGER accepted all 53 cards. In the MANAGER's own run of the real page, every landing card shows its own picture
and no file load fails (longest path 234 by the MANAGER's count). The session stays open for Adam; no more work.

## M4, 12:42: path-length FAIL fixed, cards moved

1. Done (MANAGER ruling): with `mv`, nothing deleted, the folder `UiIcons__GalleryCards__ComponentEditorTools` became
   `UiIcons__GalleryCards`, and every card `Card__ComponentEditor__<Id>__.svg` became `Card__<Id>__.svg`, in the master
   folder and in the 20-Series copy. `gen.py` and `sheet.py` point at the new folder and names; `gen.py` now finds the
   plugin through `%APPDATA%` instead of a fixed user folder.
2. Checked: a fresh `gen.py` run wrote bytes identical to before the move (53 SHA-256 hashes match); the old folder was
   not recreated; no `ComponentEditor__` file names left in either copy; the VALIDATOR's gate `v2 --final` 0 FAIL (longest
   path 235, `Card__InteriorFurnishings__CurtainsAndBlinds__.svg`) and `v3` 101 of 101 identical; lint clean; sheet 04
   redrawn from the new folder.
3. Next: nothing, unless the VALIDATOR or the MANAGER finds something.

Lesson for the MANAGER: the dialog's browser cannot open a `file://` path of 260 characters or more
(ERR_FILE_NOT_FOUND). The module root is already 162, so a long folder name and a long file name together break it:
measure the longest full path before freezing names.

## M4: the FAIL as raised (closed above)

1. FAIL: 20 card paths were 260 to 274 characters (the plugin folder alone is 162 on this PC); the longest was
   `InteriorFurnishings__CurtainsAndBlinds`. The drawings passed V2 and V3.
2. Options measured and sent to the MANAGER (longest path, spare against 259): folder renamed to `UiIcons__GalleryCards`
   252, 7 spare (my default); file prefix cut to `Card__` 257; both 235 (chosen); folder renamed to `UiCards` 238.

## M3, 12:34: done, the whole set released

1. Done: Interior Furnishings (6), Environment (12), `TextAndNotes__ModelNotes` and `Unclassified` in both folders.
   Every id the contract's section 4 lists now has its card: 53. The contract says 54 in its heading but lists 53 (the
   VALIDATOR logged the same at 12:11); nothing is missing. Contact sheet 03 (M3) and 04 (the whole set as page cards,
   in the page's order).
2. Checked: the VALIDATOR's own gate, `v2 --final` and `v3`, 0 FAIL (53 cards, 101 of 101 SVGs identical to their
   20-Series copies); `lint_svg.py --deep` clean on all 53; largest file 3.8 KB; no ink inside the 64 px margin on any card
   (checked on a 1024 render). Wide subjects (floor, roof, rooflight, shrub, hedge, landscape, vehicle, paving, sofa,
   lounger, pool table, cresting, rug, sideboard) fitted to 860 instead of 760-800, so they hold their own beside the
   tall ones; contact sheets 01 to 03 regenerated to match.
3. Next: M4, fixes from the VALIDATOR or the MANAGER.
4. MANAGER's ruling (board P3): the set is 53 cards; Home Office uses `Furniture__Office` and the stray Interior Decor
   bathroom item uses `Fixtures__BathroomFixtures`, so no new cards. M1 and M2 accepted.

## M2, 12:26: done

1. Done: Fixtures (5), Furniture (9) and Vale Garden Houses (6) in both folders (33 of 54), contact sheet 02.
2. Checked: `lint_svg.py --deep` clean on all 33 (three hairline cracks found and fixed: lounger wheel, sideboard lamp,
   cresting rings now on collars); both copies byte-identical; largest file 3.8 KB; looked at every card at 240, 120 and
   64 px. Redrawn after looking: Kitchen (stools inside the island read as a cabinet), Dining Room (chairs crossed the
   table's X frames).
3. Next: M3, Interior Furnishings (6), Environment (12), `TextAndNotes__ModelNotes`, `Unclassified`.

## Lessons (for the MANAGER to record)

1. Near-touching strokes under about one stroke apart leave hairline paper cracks that only `lint_svg.py --deep` sees:
   either overlap by a full stroke or leave a full stroke of gap; rings in a frame need collars, not tangency.
2. A figure placed in front of a framed box (stools before an island) reads as inside it at 64 px: show it in side view
   or beside the box.
3. Fitting every card's long side to one size makes wide, low subjects look smaller than tall ones on the page: fit
   wide subjects larger (860 of 1024 here, still clear of the 64 px margin) and check the whole set on one page sheet.
4. Small curved marks inside a bush or hedge read as faces at card size; tiny leaves at varied angles read as foliage.
5. The landing cards' generator draws bushes and canopies as the true union outline of circles (`cloud()` in
   `gen.py`), white inside, with an optional level cut for the ground: reusable for any vegetation glyph.

## M1, 12:14: done

1. Done: `All`, `Generic` and the 11 Building cards in both folders (13 of 54), contact sheet 01.
2. Checked: `lint_svg.py --deep` clean on all 13 (colours `#172b3a` and `#ffffff` only, strokes 14/20/28, 0.5 to 3.9 KB);
   both copies byte-identical (`cmp`); looked at every card at 240, 120 (page mock) and 64 px.
3. Next: M2, Fixtures (5), Furniture (9), Vale Garden Houses (6).
