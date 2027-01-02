-- Every art file and font PenUltimate UI draws with, by bucket. Fonts and bar textures are also
-- registered in LibSharedMedia, so players can pick them in other addons' menus.

local _, ns = ...
if not ns.ready then return end

local ROOT = "Interface\\AddOns\\PenUltimateUI\\"

local Media = {
    Bars = {},
    Pieces = {},
    Fonts = {},
}
ns.Media = Media

Media.ROOT = ROOT
Media.WHITE = "Interface\\Buttons\\WHITE8X8"

-- The game's picture of Trader's Tender, on the Traveler's Log.
Media.TENDER = "Interface\\Icons\\TradingPostCurrency"

-- Game icons for the plain Party test tiles.
Media.AURA_SAMPLE = {
    fortitude = "Interface\\Icons\\Spell_Holy_WordFortitude",
    renew = "Interface\\Icons\\Spell_Holy_Renew",
    shield = "Interface\\Icons\\Spell_Holy_PowerWordShield",
    frost = "Interface\\Icons\\Spell_Frost_FrostNova",
    sunder = "Interface\\Icons\\Ability_Warrior_Sunder",
    shadowBolt = "Interface\\Icons\\Spell_Shadow_ShadowBolt",
    polymorph = "Interface\\Icons\\Spell_Nature_Polymorph",
}

-- The weapons in a preview's hands, by hand (PlayerSwing.HANDS).
Media.WEAPON_SAMPLE = {
    main = "Interface\\Icons\\INV_Sword_04",
    off = "Interface\\Icons\\INV_Weapon_ShortBlade_05",
    ranged = "Interface\\Icons\\INV_Weapon_Bow_07",
}

-- A weapon's enchantment has no item to show (retail's Appearances).
Media.ENCHANT = "Interface\\Icons\\INV_Enchant_Disenchant"

-- A game icon that stands for a creature's own face where a preview has no unit.
-- The icon Daylight UI gives the druid bars' mana row in its Form icons layout.
Media.DRUID_MANA = "Interface\\Icons\\INV_Misc_Gem_Sapphire_02"
Media.CREATURE_FACE = "Interface\\Icons\\INV_Misc_Head_Murloc_01"

-- Game icons for the buff bars' preview.
Media.BUFF_SAMPLE = {
    might = "Interface\\Icons\\Spell_Holy_FistOfJustice",
    intellect = "Interface\\Icons\\Spell_Holy_MagicalSentry",
    wild = "Interface\\Icons\\Spell_Nature_Regeneration",
    shout = "Interface\\Icons\\Ability_Warrior_BattleShout",
    curse = "Interface\\Icons\\Spell_Shadow_CurseOfSargeras",
    poison = "Interface\\Icons\\Ability_Rogue_DualWeild",
    disease = "Interface\\Icons\\Spell_Shadow_CorpseExplode",
    potion = "Interface\\Icons\\INV_Potion_62",
}

-- Game icons for the action bar's preview, slot by slot.
-- A totem of each element, by Style.TOTEMS' keys: Searing, Stoneskin, Mana Spring and Windfury.
Media.TOTEM_SAMPLE = {
    fire = "Interface\\Icons\\Spell_Fire_SearingTotem",
    earth = "Interface\\Icons\\Spell_Nature_StoneSkinTotem",
    water = "Interface\\Icons\\Spell_Nature_ManaRegenTotem",
    air = "Interface\\Icons\\Spell_Nature_Windfury",
}
Media.BAR_SAMPLE = {
    "Interface\\Icons\\Spell_Fire_FlameBolt", "Interface\\Icons\\Spell_Frost_FrostBolt02", "Interface\\Icons\\Spell_Fire_Fireball02",
    "Interface\\Icons\\Spell_Nature_Lightning", "Interface\\Icons\\Spell_Holy_PowerWordShield", "Interface\\Icons\\Spell_Frost_FrostNova",
    "Interface\\Icons\\Spell_Nature_Polymorph", "Interface\\Icons\\Ability_Warrior_Sunder", "Interface\\Icons\\Ability_Rogue_Sprint",
    "Interface\\Icons\\Spell_Holy_Renew", "Interface\\Icons\\INV_Potion_54", "Interface\\Icons\\INV_Misc_Food_15",
}

-- What the settings' sample windows hold: worn gear from the head down, and things from a bag.
Media.GEAR_SAMPLE = {
    "Interface\\Icons\\INV_Helmet_03", "Interface\\Icons\\INV_Shoulder_02", "Interface\\Icons\\INV_Chest_Cloth_04", "Interface\\Icons\\INV_Belt_03",
    "Interface\\Icons\\INV_Gauntlets_05", "Interface\\Icons\\INV_Pants_02", "Interface\\Icons\\INV_Boots_05", "Interface\\Icons\\INV_Sword_04",
}
Media.GOODS_SAMPLE = {
    "Interface\\Icons\\INV_Fabric_Linen_01", "Interface\\Icons\\INV_Ore_Copper_01", "Interface\\Icons\\INV_Misc_Herb_07", "Interface\\Icons\\INV_Potion_54",
    "Interface\\Icons\\INV_Scroll_03", "Interface\\Icons\\INV_Misc_Food_15", "Interface\\Icons\\INV_Jewelry_Ring_03",
}

-- Study 005-E material candidates, grayscale, tinted by vertex color. Experimental: the
-- owner approved Soft Relief as the direction, not these files. Flat is WHITE. Rebuilt by
-- tools/materials.py from the continuity package's curves.
Media.Bars.SoftRelief = ROOT .. "Media\\Bars\\Soft-Relief.tga"
Media.Bars.Embedded = ROOT .. "Media\\Bars\\Embedded.tga"
Media.Bars.Glass = ROOT .. "Media\\Bars\\Glass.tga"
Media.Bars.Inlay = ROOT .. "Media\\Bars\\Inlay.tga"

-- Porcelain (meter contract 4.3): the fill field and the track's background field, 512 x 64,
-- each texel 255 x the field's tone, baked by tools/materials.py --porcelain. The bar color
-- times the intensity is the vertex color (Style.MaterialFill, Style.MaterialTrack).
Media.Bars.Porcelain = ROOT .. "Media\\Bars\\Porcelain-Fill.tga"
Media.Backs = { Porcelain = ROOT .. "Media\\Bars\\Porcelain-Back.tga" }

-- Shade overlays: black, alpha (1 - curve) / span. Drawn at alpha depth x span over a
-- flat fill, they give the studio's color x (1 - (1 - curve) x depth) at any depth.
-- Embedded's end shading is not in its shade (the full-depth file has it).
Media.Shades = {
    SoftRelief = ROOT .. "Media\\Bars\\Soft-Relief-Shade.tga",
    Embedded = ROOT .. "Media\\Bars\\Embedded-Shade.tga",
    Glass = ROOT .. "Media\\Bars\\Glass-Shade.tga",
    Inlay = ROOT .. "Media\\Bars\\Inlay-Shade.tga",
}
Media.SHADE_SPAN = { SoftRelief = 0.29, Embedded = 0.52, Glass = 0.24, Inlay = 0.43 }

-- 009-P window surface (tools/surface.py): the unlit neutral base, stretched over a panel.
-- "left" has the primary junction at the top left, "right" mirrors.
Media.SURFACE = {
    base = { left = ROOT .. "Media\\Surface\\Base-left.tga", right = ROOT .. "Media\\Surface\\Base-right.tga" },
}

-- Study 027 V2 material (tools/study027_assets.py): white, tinted at run time. slant[n] is the
-- top-left angle's mask at n x n texels (Construct.SlantSize picks one), slantOut the angle's
-- outside, slantMirror and slantOutMirror the same for a top-right angle, slantBL, slantOutBL,
-- slantBR and slantOutBR for an angle on a bottom corner; softEdge and softWedge[k] the soft outline's pieces (bloom and shadow; k from -9 to 9,
-- Construct.SoftWedge picks one); glowEdge the glow past a fill's edge; grain the source's noise,
-- tiled at one texel a pixel; leadGlow the cast's glow on its fill's free end (Construct.LeadGlow);
-- hatch one period of the protected cast's lines (Construct.HatchPeriod), tiled.
Media.SHAPES = {
    slant = {
        [16] = ROOT .. "Media\\Shapes\\Slant-TL-16.tga", [32] = ROOT .. "Media\\Shapes\\Slant-TL-32.tga",
        [64] = ROOT .. "Media\\Shapes\\Slant-TL-64.tga", [128] = ROOT .. "Media\\Shapes\\Slant-TL-128.tga",
    },
    slantOut = {
        [16] = ROOT .. "Media\\Shapes\\Slant-TL-Out-16.tga", [32] = ROOT .. "Media\\Shapes\\Slant-TL-Out-32.tga",
        [64] = ROOT .. "Media\\Shapes\\Slant-TL-Out-64.tga", [128] = ROOT .. "Media\\Shapes\\Slant-TL-Out-128.tga",
    },
    slantMirror = {
        [16] = ROOT .. "Media\\Shapes\\Slant-TR-16.tga", [32] = ROOT .. "Media\\Shapes\\Slant-TR-32.tga",
        [64] = ROOT .. "Media\\Shapes\\Slant-TR-64.tga", [128] = ROOT .. "Media\\Shapes\\Slant-TR-128.tga",
    },
    slantOutMirror = {
        [16] = ROOT .. "Media\\Shapes\\Slant-TR-Out-16.tga", [32] = ROOT .. "Media\\Shapes\\Slant-TR-Out-32.tga",
        [64] = ROOT .. "Media\\Shapes\\Slant-TR-Out-64.tga", [128] = ROOT .. "Media\\Shapes\\Slant-TR-Out-128.tga",
    },
    slantBL = {}, slantOutBL = {}, slantBR = {}, slantOutBR = {},
    softEdge = ROOT .. "Media\\Shapes\\SoftEdge.tga",
    softWedge = {},
    glowEdge = ROOT .. "Media\\Shapes\\GlowEdge.tga",
    grain = ROOT .. "Media\\Shapes\\Grain-256.tga",
    leadGlow = ROOT .. "Media\\Shapes\\LeadGlow.tga",
    hatch = ROOT .. "Media\\Shapes\\Hatch-8.tga",
    -- A Fuse's round ember and its glow (tools/control_assets.py).
    ember = ROOT .. "Media\\Controls\\Ember-16.tga",
    emberGlow = ROOT .. "Media\\Controls\\EmberGlow-32.tga",
    line = {}, soft = {},
}

-- == Art by its size on screen ==
--
-- The client smooths no slanted edge, so the art has soft ones, one screen px wide at the size it is made for. Art drawn smaller than that
-- looks rough and larger blurry, so each list has sizes so close that the nearest is a few hundredths off.

-- The sizes from lo to hi, each about by times the one before (tools/materials.py's steps).
local function steps(lo, hi, by)
    local out = { lo }
    while out[#out] < hi do
        local v = out[#out]
        out[#out + 1] = math.min(hi, math.max(v + 1, math.floor(v * by + 0.5)))
    end
    return out
end

-- Of art list by size (list.sizes, rising), the one nearest px screen px, and its size.
function Media.Nearest(list, px)
    local sizes = list.sizes
    local lo, hi, square = 1, #sizes, px * px
    while lo < hi do
        local i = math.floor((lo + hi) / 2)
        if square > sizes[i] * sizes[i + 1] then lo = i + 1 else hi = i end
    end
    return list[sizes[lo]], sizes[lo]
end

-- An angled line, by its thickness in px (tools/control_assets.py; Render.Angled).
Media.SHAPES.line.sizes = { 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32 }
for i = 8, 1, -1 do table.insert(Media.SHAPES.line.sizes, 1, 4 + i / 2) end
for i = 16, 1, -1 do table.insert(Media.SHAPES.line.sizes, 1, i / 4) end
for _, px in ipairs(Media.SHAPES.line.sizes) do Media.SHAPES.line[px] = ROOT .. "Media\\Controls\\Line-" .. px * 100 .. ".tga" end

-- A fill with two soft ends one px in, by the px it covers with them (tools/control_assets.py; Render.Slab).
Media.SHAPES.soft.sizes = steps(8, 1024, 1.08)
for _, px in ipairs(Media.SHAPES.soft.sizes) do Media.SHAPES.soft[px] = ROOT .. "Media\\Controls\\Soft-" .. px .. ".tga" end

-- The comic look's textures (tools/comic_assets.py): white, tinted at run time. tone[n] is n rows of
-- printed dots over a bar's height, tiled across, toneAspect[n] its width over its height; toneWedge[n] the same inside the wedge at a slanted
-- end; fade dots shrinking away past a fill; inkDots the dots under an aura icon's ink, rows down and across over the image. Masks over the eye panel's box: panel[side] its
-- inside, dots[side] its printed dots, cut[side] its two parts either side of an interrupt's cut.
-- pop: a talent's burst, its ink baked in, box of its radius from the middle to a side.
-- spark: the star along a talent's line and the burst where it lands, made the same way.
-- corner: dots growing into the bottom right corner of a square.
-- burst is a sheet of drawings, each aspect wide over its height: star is the star's share of that
-- width and x how far the star's middle stands ahead of the drawing's. shatter is an interrupt's sheet, each drawing
-- its left, right, top and bottom: the slash, the flash, the crack (it runs back from its right end) and four shards, the
-- last two dark ones with a colored edge. button is the sheet of a button's motion: two runs of dots shrinking to the left of a front, wide
-- px long on a button 32 px tall and drawn for its slant, a band with soft sides and a tick. ending is the sheet of what a thing that ends
-- leaves, by its cells from the top left: a burst and its heart, an outline at three widths, a dot, a shard and a stroke that point right.
-- box: from a cell's middle to its side, in radii of its drawing.
-- slam is the sheet of a critical hit's burst, by its cells: its ink with the spikes, its color and its heart. wide and high: half a cell, in
-- lengths of its longest spike. pow is the beating burst's, near behind a number and wide behind words, by their cells: its shadow, lines and rim,
-- its color with its ink line, and its dots. cloud is the AFK clock's, in those cells, with its own room round its words.
Media.COMIC = { tone = {}, toneWedge = {}, toneAspect = { [4] = 16, [6] = 8, [8] = 4, [10] = 4 }, fade = ROOT .. "Media\\Comic\\Fade.tga",
    evenDots = { file = ROOT .. "Media\\Comic\\EvenDots.tga", cols = 64, rows = 8 },
    inkDots = { file = ROOT .. "Media\\Comic\\InkDots.tga", rows = 4, across = 8 },
    burst = { file = ROOT .. "Media\\Comic\\Burst.tga", cols = 2, rows = 4, aspect = 4, star = 0.46, x = 0.1875 },
    shatter = { file = ROOT .. "Media\\Comic\\Shatter.tga", slash = { 0, 1, 0, 0.25 }, flash = { 0, 0.3125, 0.5, 1 },
        crack = { 0.375, 0.875, 0.5, 0.8125 }, shards = { { 0, 0.25, 0.25, 0.5 }, { 0.25, 0.5, 0.25, 0.5 },
            { 0.5, 0.75, 0.25, 0.5 }, { 0.75, 1, 0.25, 0.5 } } },
    button = { file = ROOT .. "Media\\Comic\\Button.tga", hover = { 0, 1, 0, 0.5, wide = 128 }, trail = { 0, 0.375, 0.5, 1, wide = 48 },
        band = { 0.40625, 0.46875, 0.5, 1 } },
    ending = { file = ROOT .. "Media\\Comic\\Ending.tga", cols = 4, rows = 2, box = 1.3, burst = 1, heart = 2, rings = { 3, 4, 5 }, dot = 6, shard = 7, stroke = 8 },
    slam = { file = ROOT .. "Media\\Comic\\Slam.tga", cols = 2, rows = 2, ink = 1, fill = 2, heart = 3, wide = 1.06, high = 0.68 },
    pow = { near = { file = ROOT .. "Media\\Comic\\Pow.tga", cols = 4, rows = 1 }, wide = { file = ROOT .. "Media\\Comic\\PowWide.tga", cols = 2, rows = 2 },
        cloud = { file = ROOT .. "Media\\Comic\\Cloud.tga", cols = 2, rows = 2, half = 0.9, high = 1.05 } },
    star = { fill = ROOT .. "Media\\Comic\\StarFill.tga", wide = 1.62, high = 1.25 },

    -- In letter heights. half and high: half a cell's width and height, number: half the width of the number it is drawn for.

    ripped = { file = ROOT .. "Media\\Comic\\Ripped.tga", cols = 2, rows = 2, half = 3.3, high = 1.15, number = 0.8 },
    call = { file = ROOT .. "Media\\Comic\\Call.tga", half = 0.78, high = 0.39 },

    -- from: how far past the number a cell begins, and wide: its width.

    strokes = { file = ROOT .. "Media\\Comic\\Strokes.tga", cols = 2, from = 0.44, wide = 0.64, high = 0.54 },

    panel = { left = ROOT .. "Media\\Comic\\Panel-L.tga", right = ROOT .. "Media\\Comic\\Panel-R.tga" },
    corner = ROOT .. "Media\\Comic\\Corner.tga",
    sun = { file = ROOT .. "Media\\Comic\\Sunburst.tga", aspect = 2 },
    rise = { file = ROOT .. "Media\\Comic\\Rise.tga", rows = 16, across = 8 },
    pop = { file = ROOT .. "Media\\Comic\\Pop.tga", box = 1.3 },
    spark = { file = ROOT .. "Media\\Comic\\Spark.tga", box = 1.25, land = ROOT .. "Media\\Comic\\Land.tga", landBox = 1.22 },
    dots = { left = ROOT .. "Media\\Comic\\PanelDots-L.tga", right = ROOT .. "Media\\Comic\\PanelDots-R.tga" },
    cut = { left = { ROOT .. "Media\\Comic\\Cut-L1.tga", ROOT .. "Media\\Comic\\Cut-L2.tga" },
        right = { ROOT .. "Media\\Comic\\Cut-R1.tga", ROOT .. "Media\\Comic\\Cut-R2.tga" } } }
for _, n in ipairs({ 4, 6, 8, 10 }) do
    Media.COMIC.tone[n] = ROOT .. "Media\\Comic\\Tone-" .. n .. ".tga"
    Media.COMIC.toneWedge[n] = ROOT .. "Media\\Comic\\ToneWedge-" .. n .. ".tga"
end

-- fades[n]: the fade with n dots across, rows of them down, tiled down.
Media.COMIC.fades = { [12] = { file = Media.COMIC.fade, rows = 6 } }
for n, rows in pairs({ [4] = 2, [6] = 6, [8] = 4, [16] = 8, [24] = 12, [32] = 8, [64] = 8 }) do
    Media.COMIC.fades[n] = { file = ROOT .. "Media\\Comic\\Fade-" .. n .. ".tga", rows = rows }
end

-- The AFK screen's dots (AfkLook.lua), growing toward the bottom and toward the top; pitch: how far apart they stand across, as a share of
-- the picture's height. One column, tiled across.
Media.COMIC.sheet = { down = ROOT .. "Media\\Comic\\DotsDown.tga", up = ROOT .. "Media\\Comic\\DotsUp.tga", pitch = 1 / 32 }

-- The same as down, for a ground a few hundred px tall.
Media.COMIC.stage = { file = ROOT .. "Media\\Comic\\DotsStage.tga", pitch = 1 / 32 }

-- Nothing at all, at any color or opacity.
Media.COMIC.clear = ROOT .. "Media\\Comic\\Clear.tga"

-- The data bar's icons (tools/data_icons.py) by their height in px: white with their ink baked in, one a cell of cell px (twice that on the 64),
-- cols across and rows down in this order.
Media.DATA_ICONS = { file = {}, sizes = { 16, 20, 24, 28, 32, 64 }, cell = 32, cols = 8, rows = 4, at = {} }
for i, name in ipairs({ "gold", "durability", "bags", "social", "friends", "guild", "system", "time", "xp", "xprate", "location", "coords", "combat",
    "volume", "ilvl", "played", "professions", "crit", "ap", "sp", "hit", "shards", "ammo", "speed", "hearth", "equipset" }) do
    Media.DATA_ICONS.at[name] = i - 1
end
for _, n in ipairs(Media.DATA_ICONS.sizes) do Media.DATA_ICONS.file[n] = ROOT .. "Media\\Comic\\DataIcons-" .. n .. ".tga" end

-- An action button's shapes (tools/comic_assets.py; ActionKeys.lua) by their box's width in px: file its inside, hole its outside, sweep a
-- cooldown's dots over it.
local BOX = ROOT .. "Media\\Comic\\KeyBox.tga"
Media.KEYS = { lean = {}, cut = {}, box = { sizes = { 128 }, [128] = { file = BOX, hole = ROOT .. "Media\\Comic\\KeyBoxHole.tga", sweep = BOX } } }
for shape, name in pairs({ lean = "KeyLean", cut = "KeyCut" }) do
    Media.KEYS[shape].sizes = steps(24, 128, 1.08)
    for _, n in ipairs(Media.KEYS[shape].sizes) do
        Media.KEYS[shape][n] = { file = ROOT .. "Media\\Comic\\" .. name .. "-" .. n .. ".tga",
            hole = ROOT .. "Media\\Comic\\" .. name .. "Hole-" .. n .. ".tga",
            sweep = ROOT .. "Media\\Comic\\" .. name .. "Sweep-" .. n .. ".tga" }
    end
end

-- The rays round a Cooldown Manager icon that lights up, by height in px: rays in the left half, their ink in the right. box: from the
-- middle to a side, in icons.
Media.RAYS = { box = 1.05, light = { 0, 0.5, 0, 1 }, ink = { 0.5, 1, 0, 1 }, sizes = steps(64, 256, 1.19) }
for _, n in ipairs(Media.RAYS.sizes) do Media.RAYS[n] = ROOT .. "Media\\Comic\\Rays-" .. n .. ".tga" end

-- The eye panels' pictures (Style.EYES.art), <key>.tga: gray, 1024 x 512, tinted at run time. The sheet of them all for a
-- creature type the game hides is a compressed .blp, an eighth of its size in memory.
Media.EYES = ROOT .. "Media\\Eyes\\"
function Media.EyeFile(key) return Media.EYES .. key .. (key == "HIDDEN" and ".blp" or ".tga") end

-- The class figures (Style.EYES.figure), <CLASS>.tga: in color with a white edge, 1024 x 512, stretched to 2:1.
Media.FIGURES = ROOT .. "Media\\Figures\\"

-- The words an interrupt shows and the burst behind them, 512 x 256; aspect is each one's own width over its height.
Media.WORDS = { shrip = { file = ROOT .. "Media\\Comic\\Shrip.tga", aspect = 1.697 },
    krakk = { file = ROOT .. "Media\\Comic\\Krakk.tga", aspect = 1.783 },
    burst = { file = ROOT .. "Media\\Comic\\Flare.tga", aspect = 1.847 } }

-- Masks for a round shape (tools/comic_assets.py), by their size in px.
Media.DISCS = { 32, 64, 128 }
Media.DISC = {}
for _, n in ipairs(Media.DISCS) do Media.DISC[n] = ROOT .. "Media\\Comic\\Disc-" .. n .. ".tga" end

-- Each class's line color (Style.M028.classes' start) in the cell of its class id, 4 x 4 cells of 64 px
-- (tools/class_lines.py): the lines of a unit whose class the client hides, picked by the secret id.
Media.CLASS_LINES = { file = ROOT .. "Media\\Shapes\\ClassLines.tga", rows = 4, cell = 64 }

-- The settings window's shapes (tools/shell_assets.py): white, tinted at run time. round[corner][n]
-- is the inside of a rounded corner at n texels (Media.Corner picks one), outer the outside of the
-- same corner; arcTR and arcBR the line along one; cutTL and cutBL a square halved along its diagonal; dots one period of the card's
-- dots, tiled; lift a round light.
Media.SHELL = { round = {}, outer = {}, cutTL = ROOT .. "Media\\Shell\\Cut-TL-64.tga",
    cutBL = ROOT .. "Media\\Shell\\Cut-BL-64.tga", dots = ROOT .. "Media\\Shell\\Dots-8.tga",
    lift = ROOT .. "Media\\Shell\\Lift-128.tga", arcTR = ROOT .. "Media\\Shell\\Arc-TR-32.tga",
    arcBR = ROOT .. "Media\\Shell\\Arc-BR-32.tga" }
for _, corner in ipairs({ "TL", "TR", "BR", "BL" }) do
    Media.SHELL.round[corner], Media.SHELL.outer[corner] = {}, {}
    for _, n in ipairs({ 16, 32, 64 }) do
        Media.SHELL.round[corner][n] = ROOT .. "Media\\Shell\\Round-" .. corner .. "-" .. n .. ".tga"
        Media.SHELL.outer[corner][n] = ROOT .. "Media\\Shell\\Outer-" .. corner .. "-" .. n .. ".tga"
    end
end

-- The PenUltimate UI logo (tools/logo.py), twice as wide as high, by its height in texels.
Media.LOGO = { aspect = 2, [128] = ROOT .. "Media\\Logo\\Logo-128.tga", [256] = ROOT .. "Media\\Logo\\Logo-256.tga" }

-- The corner image to draw r px large: kind "round" or "outer", corner "TL", "TR", "BR" or "BL".
function Media.Corner(kind, corner, r)
    return Media.SHELL[kind][corner][r <= 16 and 16 or r <= 32 and 32 or 64]
end

for _, n in ipairs({ 16, 32, 64, 128 }) do
    local S, dir = Media.SHAPES, ROOT .. "Media\\Shapes\\Slant-"
    S.slantBL[n], S.slantOutBL[n] = dir .. "BL-" .. n .. ".tga", dir .. "BL-Out-" .. n .. ".tga"
    S.slantBR[n], S.slantOutBR[n] = dir .. "BR-" .. n .. ".tga", dir .. "BR-Out-" .. n .. ".tga"
end
for k = -9, 9 do
    Media.SHAPES.softWedge[k] = ROOT .. "Media\\Shapes\\SoftWedge-" .. (k < 0 and "m" or k > 0 and "p" or "") .. math.abs(k) .. ".tga"
end
Media.GRAIN_SIZE = 256

-- The materials in the Lab's order.
Media.MATERIALS = { "Flat", "SoftRelief", "Embedded", "Glass", "Inlay", "Porcelain" }

-- Names the bars carry in every menu, by Bars key. Every name of ours in SharedMedia starts with "Comic", so they stand
-- together in a sorted list, and has at most 16 characters.
Media.BAR_NAMES = { SoftRelief = "Comic Relief", Embedded = "Comic Embedded", Glass = "Comic Glass", Inlay = "Comic Inlay",
    Porcelain = "Comic Porcelain" }

-- The backgrounds other addons can use, by the name they carry there: whole pictures that stand stretching to a box.
Media.BACKGROUNDS = { ["Comic Dots"] = Media.COMIC.rise.file, ["Comic Corner"] = Media.COMIC.corner, ["Comic Fade"] = Media.COMIC.fades[6].file,
    ["Comic Grain"] = Media.SHAPES.grain, ["Comic Slate"] = Media.SURFACE.base.left }

-- Comic Page (Study 013): Epilogue v2.112 at Instrumental 75%, SIL OFL 1.1 (Media/Fonts/OFL.txt).
-- Its keys are saved in players' settings. Built by the private tools/fonts.py; the legacy kern table carries the GPOS kerning.
Media.Fonts.Pinline600 = ROOT .. "Media\\Fonts\\ComicPage-600.ttf"
Media.Fonts.Pinline450 = ROOT .. "Media\\Fonts\\ComicPage-450.ttf"
-- The same 450 with the font's own tabular figures as its digits (owner, 2026-12-04).
Media.Fonts.Pinline450Tabular = ROOT .. "Media\\Fonts\\ComicPage-450-Tabular.ttf"

-- Asap Condensed, SIL OFL 1.1 (Media/Fonts/OFL-AsapCondensed.txt). 600 is the General font and
-- 500 the General numbers font (owner, 2026-12-16, D11); its digits are tabular. 700 is the
-- identity rail's face (owner, 2026-12-13).
Media.Fonts.AsapCondensed500 = ROOT .. "Media\\Fonts\\AsapCondensed-500.ttf"
Media.Fonts.AsapCondensed600 = ROOT .. "Media\\Fonts\\AsapCondensed-600.ttf"
Media.Fonts.AsapCondensed700 = ROOT .. "Media\\Fonts\\AsapCondensed-700.ttf"
-- The titles, tags and names on PenUltimate UI's own art, and the bolder cut a player can pick; same family and license.
Media.Fonts.AsapCondensed600Italic = ROOT .. "Media\\Fonts\\AsapCondensed-600-Italic.ttf"
Media.Fonts.AsapCondensed700Italic = ROOT .. "Media\\Fonts\\AsapCondensed-700-Italic.ttf"

-- The comic letters of titles, tags, buttons and figures: Komika Display by Apostrophic Labs, unchanged, with its maker's words
-- (Media/Fonts/Komika.txt). Small letters are small capitals. It has no "Ø", "Þ" or Russian letters.
Media.Fonts.KomikaDisplay = ROOT .. "Media\\Fonts\\KomikaDisplay.ttf"

-- Komika Axis, heavier, from the same maker and unchanged too. Nothing takes it until the player picks it.
Media.Fonts.KomikaAxis = ROOT .. "Media\\Fonts\\KomikaAxis.ttf"

-- The speech bubbles' letters, both SIL OFL 1.1, as they come: Balsamiq Sans (Media/Fonts/OFL-BalsamiqSans.txt), Russian letters too, and
-- Bangers (OFL-Bangers.txt), capitals alone.
Media.Fonts.BalsamiqSans700Italic = ROOT .. "Media\\Fonts\\BalsamiqSans-700-Italic.ttf"
Media.Fonts.Bangers400 = ROOT .. "Media\\Fonts\\Bangers-400.ttf"

-- The beating burst's letters, made from Bangers by the private tools/pow_fonts.py: a heavy line and shadow, the letters, and their upper halves.
-- They are for one use, so no menu has them.
Media.POW = { ink = ROOT .. "Media\\Fonts\\Pow-Ink.ttf", face = ROOT .. "Media\\Fonts\\Pow-Face.ttf", shine = ROOT .. "Media\\Fonts\\Pow-Shine.ttf" }

-- Our files with the Russian alphabet.
Media.CYRILLIC = { [Media.Fonts.BalsamiqSans700Italic] = true }

-- Names the fonts carry in every menu, by Fonts key.
Media.FONT_NAMES = { AsapCondensed500 = "Comic Standard", AsapCondensed600 = "Comic Text", AsapCondensed700 = "Comic Title",
    AsapCondensed600Italic = "Comic Slant Fine", AsapCondensed700Italic = "Comic Slant",
    Pinline450 = "Comic Page", Pinline600 = "Comic Page Bold", Pinline450Tabular = "Comic Page Num",
    KomikaDisplay = "Comic Letters", KomikaAxis = "Comic Smash", BalsamiqSans700Italic = "Comic Bubble", Bangers400 = "Comic Shout" }
Media.FONT_ORDER = { "KomikaDisplay", "KomikaAxis", "AsapCondensed500", "AsapCondensed600", "AsapCondensed700",
    "AsapCondensed600Italic", "AsapCondensed700Italic", "Pinline450", "Pinline600", "Pinline450Tabular", "BalsamiqSans700Italic", "Bangers400" }

-- SharedMedia names a saved pick can still hold ("lsm:Asap Condensed 600"), and the file each means. No menu lists them.
Media.OLD_NAMES = {
    font = { ["Asap Condensed 500"] = "AsapCondensed500", ["Asap Condensed 600"] = "AsapCondensed600",
        ["Asap Condensed 700"] = "AsapCondensed700", ["Asap Condensed 700 Italic"] = "AsapCondensed700Italic",
        ["Pinline 600"] = "Pinline600", ["Pinline 450"] = "Pinline450",
        ["Pinline 450 Tabular"] = "Pinline450Tabular",
        ["pUI 500"] = "AsapCondensed500", ["pUI Numbers"] = "AsapCondensed500", ["pUI 600"] = "AsapCondensed600",
        ["pUI 700"] = "AsapCondensed700", ["pUI 700 Italic"] = "AsapCondensed700Italic",
        ["PinnoUI 500"] = "AsapCondensed500", ["PinnoUI Numbers"] = "AsapCondensed500", ["PinnoUI 600"] = "AsapCondensed600",
        ["PinnoUI 700"] = "AsapCondensed700", ["PinnoUI 700 Italic"] = "AsapCondensed700Italic",
        ["Pinno 600"] = "Pinline600", ["Pinno 450"] = "Pinline450", ["Pinno 450 Tabular"] = "Pinline450Tabular" },
    statusbar = { ["Pinline.SoftRelief"] = "SoftRelief", ["Pinline.Embedded"] = "Embedded", ["Pinline.Glass"] = "Glass",
        ["Pinline.Inlay"] = "Inlay", ["Pinline.Porcelain"] = "Porcelain",
        ["pUI Soft Relief"] = "SoftRelief", ["pUI Embedded"] = "Embedded", ["pUI Glass"] = "Glass",
        ["pUI Inlay"] = "Inlay", ["pUI Porcelain"] = "Porcelain" },
}

-- Font keys a saved pick can still hold, and the key each means now.
local OLD_KEYS = { AsapCondensedNumbers = "AsapCondensed500" }

-- The menu name of a bar texture.
function Media.BarName(key) return Media.BAR_NAMES[key] or key end

-- One of Daylight UI's bar textures as a list names it: by what it looks like, since PenUltimate UI draws the bar. Its own one is a plain fill.
function Media.TheirBarName(name)
    return (name:gsub("^DaylightUI %f[%w]", ""):gsub("^DaylightUI", "Plain"))
end

local NAMES = { font = Media.FONT_NAMES, statusbar = Media.BAR_NAMES }
local KEYS = { font = {}, statusbar = {} }           -- a SharedMedia name of ours, new or old -> our key
for kind, names in pairs(NAMES) do
    for name, key in pairs(Media.OLD_NAMES[kind]) do KEYS[kind][name] = key end
    for key, name in pairs(names) do KEYS[kind][name] = key end
end

-- Our key for a "lsm:<name>" pick of one of our files or for an old key, or nil.
local function ownKey(kind, pick)
    if type(pick) ~= "string" then return nil end
    if kind == "font" and OLD_KEYS[pick] then return OLD_KEYS[pick] end
    if pick:sub(1, 4) ~= "lsm:" then return nil end
    return KEYS[kind][pick:sub(5)]
end

-- The values a menu may list for a pick saved under a SharedMedia name of ours, new or old, or an old key: our key,
-- and the pick by the name now registered. Nil for any other pick.
function Media.Listed(pick)
    for kind, names in pairs(NAMES) do
        local key = ownKey(kind, pick)
        if key then return key, "lsm:" .. names[key] end
    end
end

local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)

-- SharedMedia names a setting asked for and nobody has registered yet, by kind.
local missed = { font = {}, statusbar = {} }

-- The file SharedMedia holds under name, or nil.
local function fetch(kind, name)
    if not LSM then return nil end
    local file = LSM:Fetch(kind, name, true)
    if not file then missed[kind][name] = true end
    return file
end

-- The file for a bar texture setting: one of Media.Bars' keys, "lsm:<name>" for any
-- SharedMedia bar (Daylight UI registers its own there), or flat.
function Media.BarFile(key)
    key = ownKey("statusbar", key) or key
    if type(key) == "string" and key:sub(1, 4) == "lsm:" then return fetch("statusbar", key:sub(5)) or Media.WHITE end
    return Media.Bars[key] or Media.WHITE
end

-- The file under a bar's track for a bar texture setting: Porcelain's background field, else
-- flat.
function Media.BarBack(key) return Media.Backs[key] or Media.WHITE end

Media.FALLBACK_FONT = "Fonts\\FRIZQT__.TTF"

-- The game's fonts for the alphabets a face lacks, as the game's own font families use them.
-- Roman is always the chosen face; Russian is too when it has the letters.
Media.ALPHABETS = { "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }
Media.ALPHABET_FONTS = {
    russian = "Fonts\\FRIZQT___CYR.TTF",
    korean = "Fonts\\2002.ttf",
    simplifiedchinese = "Fonts\\ARKai_T.ttf",
    traditionalchinese = "Fonts\\blei00d.TTF",
}
Media.CYRILLIC_FILE = "frizqt___cyr.ttf"

-- == General font (ledger 1.9ah item 1) ==

-- PenUltimate UI's General font, General numbers font and General heading font: font keys a component's
-- font setting names to follow them, as Daylight UI's "general" follows its General font. "general"
-- stays the player's Daylight UI font. Numbers have their own General pick, so they keep tabular figures
-- whatever the General font is (1.9j). Headings follow the General font until they have a pick of their own.
Media.GENERAL = "pinlineGeneral"
Media.GENERAL_NUMBERS = "pinlineNumbers"
Media.GENERAL_HEADING = "pinlineHeading"
Media.GENERAL_WINDOW = "pinnoWindow"   -- the words in Daylight UI's windows (WindowText.lua)
Media.DAYLIGHT = "general"
Media.GENERAL_KEY = "general"   -- the Layout store id
Media.GENERAL_DEFAULTS = { font = "AsapCondensed600", numberFont = "AsapCondensed500", headingFont = "AsapCondensed600",
    windowTextFont = "Pinline450" }
Media.GENERAL_FOLLOW = { keys = { "font", "numberFont", "headingFont", "windowTextFont" }, inherits = { headingFont = "font" } }

-- Each General key's setting.
local PICKS = { [Media.GENERAL] = "font", [Media.GENERAL_NUMBERS] = "numberFont", [Media.GENERAL_HEADING] = "headingFont",
    [Media.GENERAL_WINDOW] = "windowTextFont" }

local general, generalOf     -- the filled General store and the table it was filled from

-- The General settings: the player's, else the defaults (read before PenUltimate UI's settings
-- exist, or while the player has set none). Reading never makes a store; create does, for a set.
function Media.GeneralStore(create)
    local L = ns.Layout
    local s = L and L.Peek(Media.GENERAL_KEY)
    if type(s) ~= "table" then
        s = create and L and L.Store(Media.GENERAL_KEY) or nil
        if not s then return Media.GENERAL_DEFAULTS end
    end
    if generalOf ~= s then
        general, generalOf = L.Fill(s, Media.GENERAL_DEFAULTS, Media.GENERAL_FOLLOW), s
    end
    return general
end

-- The font key a General pick stands for, never itself a General key.
local function generalPick(key)
    local st = Media.GeneralStore()
    local pick = PICKS[key] or "font"
    local v = st[pick]
    if type(v) ~= "string" or PICKS[v] then v = Media.GENERAL_DEFAULTS[pick] end
    return v
end
Media.GeneralPick = generalPick

-- The faces of PenUltimate UI's own titles, tags, buttons and figures, and of players' names among them, which keep their small letters.
Media.TITLE, Media.SLANT = "KomikaDisplay", "AsapCondensed600Italic"

-- The settings window's heading face: the General heading font once the player picked one, else the comic
-- letters while the General font is Asap Condensed, else the General font.
function Media.HeadingKey()
    local st = Media.GeneralStore()
    if st ~= Media.GENERAL_DEFAULTS and type(rawget(st, "headingFont")) ~= "nil" then return Media.GENERAL_HEADING end
    local pick = generalPick(Media.GENERAL)
    if (ownKey("font", pick) or pick):find("^AsapCondensed") then return Media.TITLE end
    return Media.GENERAL
end

-- The face of the big italic texts (the comic look's percent, cast and spell words): the settings
-- window's heading face.
Media.DISPLAY = "pinlineDisplay"

-- The face of a player's name where a title would stand, as in a tooltip and on a name's tag in the chat.
Media.NAME = "pinnoName"

local function nameKey()
    local face = Media.HeadingKey()
    return face == Media.TITLE and Media.SLANT or face
end

-- A font key's name in menus.
function Media.FontName(key)
    key = ownKey("font", key) or key
    if Media.FONT_NAMES[key] then return Media.FONT_NAMES[key] end
    if key == Media.DAYLIGHT then return "Daylight UI font" end
    if key == Media.DISPLAY then
        local face = Media.HeadingKey()
        return Media.FontName(PICKS[face] and generalPick(face) or face) .. " (Titles)"
    end
    if key == Media.NAME then
        local face = nameKey()
        return Media.FontName(PICKS[face] and generalPick(face) or face) .. " (Names)"
    end
    if type(key) == "string" and key:sub(1, 4) == "lsm:" then return key:sub(5) end
    return tostring(key)
end

-- The value Daylight UI's General font takes for a PenUltimate UI font key ("lsm:<name>" for ours,
-- registered below), or nil for "general": the player's own Daylight UI font, nothing held.
function Media.DaylightFontKey(key)
    key = ownKey("font", key) or key
    if Media.Fonts[key] then return "lsm:" .. (Media.FONT_NAMES[key] or key) end
    if type(key) ~= "string" or key == Media.DAYLIGHT then return nil end
    return key
end

-- Holds Daylight UI's General font at PenUltimate UI's while PenUltimate UI is on, so Daylight UI's
-- text that follows General takes it (owner's clarification of 1.9ah item 1); releases it
-- otherwise. Daylight UI keeps the player's value and puts it back (Daylight.Font).
function Media.ApplyGeneral()
    local D = ns.Daylight
    if not D then return end
    local want = ns.IsOn("enabled") and ns.mod ~= nil and Media.DaylightFontKey(generalPick(Media.GENERAL)) or nil
    D.Font.Hold(want)
end

-- The file for a window's words of one kind: "body", "strong" (a name, a step heavier) or "numbers" (figures of one width). A family
-- without that face gives its picked one.
local KIN = {
    Pinline450 = { strong = "Pinline600", numbers = "Pinline450Tabular" }, Pinline450Tabular = { strong = "Pinline600" },
    AsapCondensed500 = { strong = "AsapCondensed600" },
    AsapCondensed600 = { strong = "AsapCondensed700", numbers = "AsapCondensed500" },
}

function Media.WindowFile(face)
    local pick = generalPick(Media.GENERAL_WINDOW)
    pick = ownKey("font", pick) or pick
    local kin = KIN[pick]
    return Media.FontFile(kin and kin[face] or pick)
end

-- Dropdown choices { value, text, nil, font key } for a font setting: PenUltimate UI's General pick
-- first, named after the font it stands for (Daylight UI's convention), then the face of the big italic texts, PenUltimate UI's fonts,
-- the player's Daylight UI font and every SharedMedia font (Daylight UI's own included).
-- kind "numbers" leads with the General numbers font, kind "heading" with the General heading font
-- before the General one; kind "base" (the General settings themselves) has no General pick.
function Media.FontChoices(kind)
    local out = {}
    if kind == "heading" then
        local g = Media.GENERAL_HEADING
        out[1] = { g, Media.FontName(generalPick(g)) .. " (General heading)", nil, g }
    end
    if kind ~= "base" then
        local g = kind == "numbers" and Media.GENERAL_NUMBERS or Media.GENERAL
        out[#out + 1] = { g, Media.FontName(generalPick(g)) .. (kind == "numbers" and " (General numbers)" or " (General)"), nil, g }
        out[#out + 1] = { Media.DISPLAY, Media.FontName(Media.DISPLAY), nil, Media.DISPLAY }
        out[#out + 1] = { Media.NAME, Media.FontName(Media.NAME), nil, Media.NAME }
    end
    for _, key in ipairs(Media.FONT_ORDER) do out[#out + 1] = { key, Media.FONT_NAMES[key], nil, key } end
    out[#out + 1] = { Media.DAYLIGHT, "Daylight UI font", nil, Media.DAYLIGHT }
    for _, name in ipairs(LSM and LSM:List("font") or {}) do
        if not KEYS.font[name] then out[#out + 1] = { "lsm:" .. name, name, nil, "lsm:" .. name } end
    end
    return out
end

-- Dropdown choices for a bar texture { value, text, file }: PenUltimate UI's materials, then every
-- SharedMedia bar; the file is the list's preview.
-- Font choices carry their own key fourth: dropdowns draw each name in its font.
function Media.BarChoices()
    local out = {}
    for _, key in ipairs(Media.MATERIALS) do
        out[#out + 1] = { key, Media.BarName(key), Media.BarFile(key) }
    end
    for _, name in ipairs(LSM and LSM:List("statusbar") or {}) do
        if not KEYS.statusbar[name] then out[#out + 1] = { "lsm:" .. name, Media.TheirBarName(name), Media.BarFile("lsm:" .. name) } end
    end
    return out
end

-- The file for a font setting: a General key is PenUltimate UI's General pick, "general" (or none)
-- the player's own Daylight UI font (theirs, not the one PenUltimate UI holds), "lsm:<name>" any
-- SharedMedia font, a Media.Fonts key one of ours, anything else a Daylight UI font key.
function Media.FontFile(key)
    local API = ns.API
    if key == Media.DISPLAY then key = Media.HeadingKey() elseif key == Media.NAME then key = nameKey() end
    if PICKS[key] then key = generalPick(key) end

    -- A SharedMedia name of ours draws our file, whoever registered it first.

    key = ownKey("font", key) or key
    if Media.Fonts[key] then return Media.Fonts[key] end
    local D = ns.Daylight
    local own = (key == nil or key == Media.DAYLIGHT) and D and D.Font and D.Font.PlayerFont()
    if own and type(API.FontFile) == "function" then return API.FontFile(own) end
    if type(key) == "string" and key:sub(1, 4) == "lsm:" and LSM then
        local file = fetch("font", key:sub(5))
        if file then return file end
    elseif type(key) == "string" and key ~= "general" and type(API.FontFile) == "function" then
        return API.FontFile(key)
    end
    return type(API.Font) == "function" and API.Font() or Media.FALLBACK_FONT
end

-- A plain name as the font setting key can write it: the comic letters have "ø" and "þ", drawn as capitals, and no "Ø" or "Þ".
function Media.Spelled(key, name)
    if Media.FontFile(key) ~= Media.Fonts.KomikaDisplay then return name end
    return (name:gsub("Ø", "ø"):gsub("Þ", "þ"))
end

-- The game's own size grabber, shown on a window's corner only while unlocked (Daylight UI
-- uses the same art for its meter's grip).
Media.GRIP = {
    up = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up",
    highlight = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight",
    down = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down",
}

-- The cut-out status icons (tools/status_icons.py): <name>-<n>.tga holds the icon at n px at the top left of a canvas.
-- ICONS: an icon's key -> its name. ICON_SIZES: a file's n -> its canvas.
Media.ICONS = {
    leader = "Leader", rest = "Rest", combat = "Combat", pvp = "PvP", pvpHorde = "PvPHorde", pvpAlliance = "PvPAlliance",
    tank = "Tank", healer = "Healer", damage = "Damage", ready = "Ready", notready = "NotReady", waiting = "Waiting",
    summonWaiting = "SummonWaiting", summonYes = "SummonYes", summonNo = "SummonNo", rezCast = "RezCast", rezOffer = "RezOffer",
    kill = "Kill", skull = "Skull", skullWhole = "SkullWhole", rare = "Rare", elite = "Elite", rareElite = "RareElite", boss = "Boss",
    search = "Search", addons = "Addons", puzzle = "Puzzle", happy = "Happy", content = "Content", unhappy = "Unhappy",
}
Media.ICON_SIZES = { [12] = 32, [16] = 32, [20] = 32, [24] = 32, [28] = 32, [32] = 32, [64] = 64 }
Media.ICON_MASTER = 64

-- The icons whose color is a setting: under their lines, <name>Fill-<n>.tga is their shape, <name>Light-<n>.tga and <name>Dark-<n>.tga
-- its parts in light and in shadow, all white (Render.Tones).
Media.ICON_TINTED = { Search = true, Addons = true, Puzzle = true, Kill = true, Skull = true, Elite = true, Rare = true, RareElite = true, Boss = true,
    Happy = true, Content = true, Unhappy = true }

-- The minimap's icons: <name>Shade-<n>.tga is their whole shape, white, for their shadow.
Media.ICON_SHADED = { Search = true, Addons = true, Puzzle = true }

-- The icons a nameplate or the target's name shows in a box of its own: <name>Bare-<n>.tga and its tints are the icon larger, with no line round it.
Media.ICON_BARE = { Elite = true, Rare = true, RareElite = true, Boss = true }

local SMALL = { 12, 16, 20, 24, 28, 32 }

-- The size of icon nearest n px.
function Media.IconSize(n)
    local near = SMALL[1]
    for _, size in ipairs(SMALL) do if math.abs(size - n) < math.abs(near - n) then near = size end end
    return near
end

-- The size of the skull that stands for a level written px high, in a box room px high: a third larger than the digits' font, since its
-- line and the room round it take that much, at a size it has a file for. The box holds it unless the level itself is larger.
function Media.SkullSize(px, room)
    local want, best = px * 4 / 3, nil
    room = math.max(room, px)
    if want >= SMALL[1] and want <= SMALL[#SMALL] then
        for _, size in ipairs(SMALL) do
            if size <= room and not (best and math.abs(best - want) <= math.abs(size - want)) then best = size end
        end
    end
    return best or math.floor(math.min(want, room) + 0.5)
end

-- The skull as a part of a text on frame f written size high, in f's units, in a row room high. c: its color, near white without one.
function Media.SkullText(f, size, room, c)
    local px = ns.Geometry.Px(f, 1)
    local file, n, canvas = Media.Icon("skullWhole", Media.SkullSize(size / px, math.floor(room / px + 0.01)))
    local side = n * px
    return ("|T%s:%.2f:%.2f:0:0:%d:%d:0:%d:0:%d%s|t"):format(file, side, side, canvas, canvas, n, n,
        c and (":%d:%d:%d"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) or "")
end

-- Icon key drawn n px: the smallest file that is not drawn larger than it is (the master past them all), its px within the
-- file, the file's canvas, a tinted icon's { fill, light, dark } and a shaded icon's shape. bare: with no line round it, if it has one so.
function Media.Icon(key, n, bare)
    local name = Media.ICONS[key]
    if not name then return nil end
    local size = Media.ICON_MASTER
    for _, small in ipairs(SMALL) do
        if n <= small then
            size = small
            break
        end
    end
    local path, tail = ROOT .. "Media\\Icons\\" .. name .. (bare and Media.ICON_BARE[name] and "Bare" or ""), "-" .. size .. ".tga"
    return path .. tail, size, Media.ICON_SIZES[size],
        Media.ICON_TINTED[name] and { fill = path .. "Fill" .. tail, light = path .. "Light" .. tail, dark = path .. "Dark" .. tail } or nil,
        Media.ICON_SHADED[name] and path .. "Shade" .. tail or nil
end

-- The minimap's new mail envelope (tools/status_icons.py), in a tinted, shaded icon's files (above) at n px wide, at the top left of a square canvas, for each even n, drawn 1:1. ratio: its height for its width, in even px.
Media.MAIL = { min = 16, max = 40, step = 2, ratio = 0.81 }

-- An envelope n px wide: the file of its lines, its { fill, light, dark }, its whole shape, its height in px and the canvas's side.
function Media.MailIcon(n)
    local path, tail = ROOT .. "Media\\Icons\\Mail", "-" .. n .. ".tga"
    return path .. tail, { fill = path .. "Fill" .. tail, light = path .. "Light" .. tail, dark = path .. "Dark" .. tail }, path .. "Shade" .. tail, 2 * math.floor(n * Media.MAIL.ratio / 2 + 0.5), n <= 32 and 32 or 64
end

-- The class portraits: collections of 256 px opaque square art, masked and housed at run time. The comic look's two come
-- first (tools/comic_portraits.py), then Study 058-B's four in its order. Every one has the nine Classic classes, and the
-- comic look's two the retail ones too.
Media.PORTRAIT_COLLECTIONS = { "Figure", "Eyes", "ClassInk", "HeavyInk", "CelInk", "Halftone" }
Media.PORTRAIT_NAMES = { Figure = "Splash figure", Eyes = "Comic eyes", ClassInk = "Class Ink", HeavyInk = "Heavy Ink", CelInk = "Cel Ink", Halftone = "Halftone" }
Media.PORTRAIT_CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
Media.RETAIL_CLASSES = { "DEATHKNIGHT", "DEMONHUNTER", "MONK", "EVOKER" }
local RETAIL_ART = { Figure = true, Eyes = true }
Media.PORTRAITS = {}
for _, c in ipairs(Media.PORTRAIT_COLLECTIONS) do
    local set = {}
    for _, list in ipairs({ Media.PORTRAIT_CLASSES, RETAIL_ART[c] and Media.RETAIL_CLASSES or {} }) do
        for _, token in ipairs(list) do set[token] = ROOT .. "Media\\Portraits\\" .. c .. "\\" .. token .. ".tga" end
    end
    Media.PORTRAITS[c] = set
end

-- A collection's art for a class token, or nil for a collection or token with no file. A
-- secret token is never used as a key.
function Media.Portrait(collection, token)
    if issecretvalue and (issecretvalue(collection) or issecretvalue(token)) then return nil end
    local set = type(collection) == "string" and Media.PORTRAITS[collection]
    if not set or type(token) ~= "string" then return nil end
    return set[token]
end

-- The same art made small by tools/portrait_icons.py, for an icon px screen pixels high: the smallest file that is not
-- drawn larger than it is, the 256 px art past them all. Nil as Media.Portrait gives it.
Media.PORTRAIT_ICONS = { 32, 64, 128 }
function Media.PortraitIcon(collection, token, px)
    local file = Media.Portrait(collection, token)
    if not file then return nil end
    for _, n in ipairs(Media.PORTRAIT_ICONS) do
        if px <= n then return ROOT .. "Media\\PortraitIcons\\" .. collection .. "\\" .. token .. "-" .. n .. ".tga" end
    end
    return file
end

-- The same art cut to a circle inside a ring in the class color (tools/portrait_icons.py), for an icon px screen pixels high in
-- a place whose own icon is round. Nil as Media.Portrait gives it.
Media.ROUND_ICONS = { 32, 64, 128 }
local round = {}
for _, c in ipairs(Media.PORTRAIT_COLLECTIONS) do
    round[c] = {}
    for _, n in ipairs(Media.ROUND_ICONS) do
        local set = {}
        for token in pairs(Media.PORTRAITS[c]) do
            set[token] = ROOT .. "Media\\PortraitIcons\\" .. c .. "\\" .. token .. "-round-" .. n .. ".tga"
        end
        round[c][n] = set
    end
end
function Media.RoundIcon(collection, token, px)
    if not Media.Portrait(collection, token) then return nil end
    return round[collection][px <= 32 and 32 or px <= 64 and 64 or 128][token]
end

-- The class and spec symbols (tools/class_symbols.py): Symbols-<n>.tga has Forever's 36 at n px, six to a row, the classes in
-- PORTRAIT_CLASSES' order and then each one's specs, each in a cell of n + 2 px. Retail-<n>.tga has what only retail has the same
-- way, half as high, with Guardian last. A class's specs are the game's ids, first those of Forever's talent trees in their order.
Media.SPECS = { WARRIOR = { 71, 72, 73 }, PALADIN = { 65, 66, 70 }, HUNTER = { 253, 254, 255 }, ROGUE = { 259, 260, 261 },
    PRIEST = { 256, 257, 258 }, SHAMAN = { 262, 263, 264 }, MAGE = { 62, 63, 64 }, WARLOCK = { 265, 266, 267 }, DRUID = { 102, 103, 105, 104 },
    DEATHKNIGHT = { 250, 251, 252 }, DEMONHUNTER = { 577, 581, 1480 }, MONK = { 268, 269, 270 }, EVOKER = { 1467, 1468, 1473 } }
Media.SYMBOL_SIZES = { 16, 18, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 36, 40, 48, 64 }
local SHEETS, CELL = {}, {}                         -- set -> size -> its file; class or spec -> its set and place there
local function symbolSet(set, classes, tall)
    SHEETS[set] = {}
    for _, n in ipairs(Media.SYMBOL_SIZES) do
        local side = n <= 19 and 128 or n <= 40 and 256 or 512
        SHEETS[set][n] = { file = ROOT .. "Media\\ClassSymbols\\" .. set .. "-" .. n .. ".tga", side = side, high = side * tall }
    end
    for i, token in ipairs(classes) do
        CELL[token] = { set, i - 1 }
        for k = 1, 3 do CELL[Media.SPECS[token][k]] = { set, #classes + (i - 1) * 3 + k - 1 } end
    end
end
symbolSet("Symbols", Media.PORTRAIT_CLASSES, 1)
symbolSet("Retail", Media.RETAIL_CLASSES, 0.5)
CELL[104] = { "Retail", 16 }

-- The symbol of a spec, or of its class when spec is nil, for an icon px screen pixels high: the smallest sheet that is not drawn
-- larger than it is (the largest past them all) and its coordinates there. Nil for a class with none or a secret one.
function Media.ClassSymbol(token, px, spec)
    if issecretvalue and issecretvalue(token) then return nil end
    local cell = type(token) == "string" and CELL[token]
    if not cell then return nil end
    cell = spec and CELL[spec] or cell
    local size = Media.SYMBOL_SIZES[#Media.SYMBOL_SIZES]
    for _, n in ipairs(Media.SYMBOL_SIZES) do
        if px <= n then
            size = n
            break
        end
    end
    local sheet, at = SHEETS[cell[1]][size], cell[2]
    local x, y = at % 6 * (size + 2) + 1, math.floor(at / 6) * (size + 2) + 1
    return sheet.file, x / sheet.side, (x + size) / sheet.side, y / sheet.high, (y + size) / sheet.high
end

-- The game's shield art the heal predictions wear (Daylight UI's UF.OVERSHIELD names the same).
Media.SHIELD = "Interface\\RaidFrame\\Shield-Overlay"
Media.SHIELD_GLOW = "Interface\\RaidFrame\\Shield-Overshield"

-- The game's icon of the item in the tooltip's settings preview.
Media.TIP_SAMPLE = "Interface\\Icons\\INV_Chest_Cloth_04"

-- The game's player arrow on the minimap, for the map's settings preview.
Media.MAP_ARROW = "Interface\\Minimap\\MinimapArrow"

-- Daylight UI's own media used where it is (public API.Media), never copied: the heal absorb's
-- stripes and the aura icon's inner shade, and what its own outline draws on a member's aura icons
-- (Style.Shell). Nil when Daylight UI does not give it.
Media.DAYLIGHT_FILES = { stripes = "exec-stripes.png", innerShadow = "inner-shadow.png", healTip = "heal-tip.png",
    healFlow = "heal-flow.png", healFlowLeft = "heal-flow-l.png", glow = "glow.png", corner = "corner.png", fillet = "fillet.png",
    shadow = "shadow.png", shadowRound = "shadow-round-6.png", holeTL = "mask-hole-tl.png", holeTR = "mask-hole-tr.png",
    holeBL = "mask-hole-bl.png", holeBR = "mask-hole-br.png" }

-- A SharedMedia bar texture by its name, or nil (Daylight UI's UF.ShieldTexture lookup, v2.8.2
-- UnitFrames.lua, through LibSharedMedia instead of its internal DUI.Media.Fetch).
function Media.SharedBar(name)
    if type(name) ~= "string" then return nil end
    return fetch("statusbar", name)
end

function Media.Daylight(key)
    local API, name = ns.API, Media.DAYLIGHT_FILES[key]
    if not name or type(API) ~= "table" or type(API.Media) ~= "function" then return nil end
    local file = API.Media(name)
    return type(file) == "string" and file or nil
end

-- Every file the settings window and its previews may draw, once each and in a fixed order: the
-- shapes, surfaces, bars and icons, the media borrowed from Daylight UI, the game's shield
-- and the previews' sample icons. Portraits are not in it (Warm.lua adds the ones shown).
function Media.SettingsFiles()
    local out, seen = {}, {}
    local function add(v)
        if type(v) == "table" then
            for _, x in pairs(v) do add(x) end
        elseif type(v) == "string" and not seen[v] then
            seen[v] = true
            out[#out + 1] = v
        end
    end
    add({ Media.SHAPES, Media.SHELL, Media.LOGO, Media.SURFACE, Media.Bars, Media.Backs, Media.Shades,
        Media.COMIC, Media.DISC, Media.WORDS, Media.SHIELD, Media.SHIELD_GLOW, Media.GRIP, Media.AURA_SAMPLE, Media.WEAPON_SAMPLE, Media.CREATURE_FACE,
        Media.BUFF_SAMPLE, Media.TOTEM_SAMPLE, Media.BAR_SAMPLE, Media.GEAR_SAMPLE, Media.GOODS_SAMPLE, Media.TIP_SAMPLE, Media.MAP_ARROW })
    for key in pairs(Media.ICONS) do
        for n in pairs(Media.ICON_SIZES) do
            for _, bare in ipairs({ false, true }) do
                local file, _, _, tints, shade = Media.Icon(key, n, bare)
                add({ file, tints, shade })
            end
        end
    end
    for key in pairs(Media.DAYLIGHT_FILES) do add(Media.Daylight(key)) end
    table.sort(out)
    return out
end

-- Registers a font, a bar or a background of ours. The fonts hold Latin letters, those of Media.CYRILLIC Russian ones too: no Korean or
-- Chinese.
local function register(kind, name, file)
    LSM:Register(kind, name, file, kind == "font" and LSM.LOCALE_BIT_western + (Media.CYRILLIC[file] and LSM.LOCALE_BIT_ruRU or 0) or nil)
end

-- Registers the old names Daylight UI's own saved picks hold, so those keep their file. An old name nobody holds stays
-- out of every list.
function Media.KeepOldNames()
    if not LSM then return end
    for _, held in ipairs(ns.Daylight.SharedPicks()) do
        local kind, name = held[1], held[2]
        local key = Media.OLD_NAMES[kind][name]
        if key then register(kind, name, (kind == "font" and Media.Fonts or Media.Bars)[key]) end
    end
end

if LSM then
    for key, file in pairs(Media.Fonts) do register("font", Media.FONT_NAMES[key] or key, file) end
    for key, file in pairs(Media.Bars) do register("statusbar", Media.BarName(key), file) end
    for name, file in pairs(Media.BACKGROUNDS) do register("background", name, file) end

    -- An addon that loads late brings a name a setting already asked for: everything is drawn again, once for all it brings.

    local pending = false
    LSM.RegisterCallback(Media, "LibSharedMedia_Registered", function(_, kind, name)
        if not (missed[kind] and missed[kind][name]) then return end
        missed[kind][name] = nil
        if pending then return end
        pending = true
        C_Timer.After(0, function()
            pending = false
            if ns.mod then ns.ApplyAll() end
            if ns.Workspace then ns.Workspace.Refresh() end
        end)
    end)
end
