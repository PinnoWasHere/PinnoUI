local _, ns = ...
if not ns.ready then return end

-- The settings of the look before the comic look, brought up to date once for each profile.
--
-- A store keeps defaults an earlier build filled in, and Daylight UI saves a color without the parts
-- that equal its default. Under new defaults the first would keep an old piece and the second would
-- mix two colors. So a value that is still its former default follows the new one, and a color the
-- player set gets its missing parts from the former default. Every other value is the player's and stays.
--
-- MODULE and STORES hold the former defaults that changed: MODULE by settings family, STORES by store.
-- A unit's own values come before UNIT's.

local Former = {}
ns.Former = Former

local MODULE = {
    actionbars = {
        border = "graphite", panelBorderColor = "graphite",
        panelBorderCustom = { 0.2039216, 0.2431373, 0.2509804 }, panelBorderSize = 1.25,
    },
    banners = {
        questTrackColor = { 0.08627451, 0.09411765, 0.09803922 },
        repTrackColor = { 0.08627451, 0.09411765, 0.09803922 },
    },
    buffs = {
        edgeColor = { 0.2039216, 0.2431373, 0.2509804 }, edgeSource = "category",
    },
    combo = {
        edgeColor = { 0.2039216, 0.2431373, 0.2509804 }, edgeSize = 1, hatchAlpha = 0.08,
        housingColor = { 0.07058824, 0.09411765, 0.1019608 }, plateEdgeColor = { 0.2039216, 0.2431373, 0.2509804 },
        plateHatchAlpha = 0.08, plateHousingColor = { 0.07058824, 0.09411765, 0.1019608 },
    },
    druidBars = {
        edgeColor = { 0.2039216, 0.2431373, 0.2509804 }, edgeSize = 1.5, edgeSource = "resource",
        energyEnd = { 0.7921569, 0.5411765, 0.01568627 }, energyStart = { 0.9803922, 0.8, 0.08235294 },
        hatchAlpha = 0.1, manaEnd = { 0.007843137, 0.5176471, 0.7803922 },
        manaStart = { 0.2196078, 0.7411765, 0.972549 }, rageEnd = { 0.6, 0.1058824, 0.1058824 },
        rageStart = { 0.8627451, 0.1490196, 0.1490196 }, wellColor = { 0.1019608, 0.1254902, 0.1333333 },
    },
    minimap = {
        dividerColor = { 0.3254902, 0.3803922, 0.4039216 }, mapBorderColor = "class",
        mapBorderCustom = { 0.2039216, 0.2431373, 0.2509804 }, mapBorderSize = 1.25, shadowAlpha = 0.8,
        shadowColor = { 0.01960784, 0.02352941, 0.02745098 }, shadowSize = 3, stripBorderColor = "class",
        stripBorderCustom = { 0.2039216, 0.2431373, 0.2509804 }, stripBorderSize = 1.25,
        textColor = { 0.9372549, 0.8823529, 0.7607843 }, wellColor = { 0.1019608, 0.1254902, 0.1333333 },
    },
    plates = {
        bloomAlpha = 0.24, body = "D", edgeCustom = { 0.2039216, 0.2431373, 0.2509804 }, edgeSize = 1.25,
        edgeSource = "pair", faceAlpha = 0.9, faceDark = { 0.7098039, 0.172549, 0.1960784 },
        faceLight = { 0.9372549, 0.3843137, 0.3215686 }, faceSource = "pair", hatch = true,
        levelColor = { 1, 0.9568627, 0.8745098 }, levelWellColor = { 0.145098, 0.172549, 0.1882353 },
        nameColor = { 1, 0.9568627, 0.8745098 }, questAlpha = 0.9, railEdgeSize = 1.25,
        railWellColor = { 0.1019608, 0.1254902, 0.1333333 }, shadowAlpha = 0.74, threatAlpha = 0.9,
        wellColor = { 0.1019608, 0.1254902, 0.1333333 },
    },
    portraits = {
        arenaSize = 32, collection = "CelInk", edgeSize = 1.5, edgeSource = "class", partySize = 24, player = true,
        playerSize = 32, shape = "bevel", target = true, targetSize = 32,
    },
    tooltips = {
        borderColor = { 0.2039216, 0.2431373, 0.2509804 }, borderSize = 1.25, borderSource = "class",
    },
    totems = {
        edgeColor = { 0.2039216, 0.2431373, 0.2509804 },
    },
    windows = {
        bodyAlpha = 0.75, bodyColor = { 0.08627451, 0.09411765, 0.09803922 },
        borderColor = { 0.2039216, 0.2431373, 0.2509804 }, borderSize = 1.25, borderSource = "class",
        buttonAlpha = 0.85, buttonColor = { 0.08627451, 0.09411765, 0.09803922 }, buttonEdgeAlpha = 0.45,
        buttonEdgeColor = { 0.2039216, 0.2431373, 0.2509804 }, buttonEdgeSize = 1, buttonEdgeSource = "class",
        buttonPrimaryColor = { 0.2039216, 0.2431373, 0.2509804 }, buttonPrimarySource = "class",
        shadowAlpha = 0.26, trackerBodyAlpha = 0.38, trackerRuleAlpha = 0.75, trackerShadowAlpha = 0.25,
    },
}

local UNIT = {
    ["amount.alpha"] = 0.74, ["amount.font"] = "pinlineNumbers", ["amount.outline"] = "", ["amount.shadow"] = true, ["amount.size"] = 9.166667,
    ["amount.source"] = "classdark", ["auras.buffSpot"] = "above", ["auras.debuffSpot"] = "above",
    ["auras.look"] = "quiet", ["auras.quietEdge"] = { 0.2039216, 0.2431373, 0.2509804 },
    ["border.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["border.hitSize"] = 2, ["border.size"] = 1.5,
    ["castBloom.alpha"] = 0.24, ["castBloom.custom"] = { 0.7764706, 0.6078431, 0.2901961 },
    ["castChannel.color1"] = { 0.3176471, 0.4196078, 0.4666667 },
    ["castChannel.color2"] = { 0.5686275, 0.7215686, 0.7686275 },
    ["castChannel.color3"] = { 0.8823529, 0.9647059, 0.9686275 },
    ["castCompleted.color1"] = { 0.1411765, 0.4235294, 0.2980392 },
    ["castCompleted.color2"] = { 0.254902, 0.6, 0.4039216 },
    ["castCompleted.color3"] = { 0.654902, 0.9137255, 0.7372549 }, ["castEdge.alpha"] = 0.95,
    ["castEdge.custom"] = { 0.972549, 0.8901961, 0.6705882 }, ["castEdge.size"] = 1.5,
    ["castEdge.source"] = "state", ["castFault.alpha"] = 1, ["castGlow.alpha"] = 0.65,
    ["castGlow.custom"] = { 0.972549, 0.8901961, 0.6705882 },
    ["castInterrupted.color1"] = { 0.1019608, 0.1254902, 0.1333333 },
    ["castInterrupted.color2"] = { 0.1019608, 0.1254902, 0.1333333 },
    ["castInterrupted.color3"] = { 0.9686275, 0.5843137, 0.5098039 },
    ["castNormal.color1"] = { 0.5333333, 0.3960784, 0.172549 },
    ["castNormal.color2"] = { 0.7764706, 0.6078431, 0.2901961 },
    ["castNormal.color3"] = { 0.972549, 0.8901961, 0.6705882 },
    ["castProtected.color1"] = { 0.2313725, 0.2666667, 0.2941176 },
    ["castProtected.color2"] = { 0.4078431, 0.4627451, 0.4980392 },
    ["castProtected.color3"] = { 0.6666667, 0.7176471, 0.7490196 }, ["castRim.alpha"] = 0.85,
    ["castRim.custom"] = { 0.7764706, 0.6078431, 0.2901961 }, ["castRim.size"] = 1.25,
    ["castRim.source"] = "state", ["castShadow.alpha"] = 0.65, ["castShape.cut"] = 5, ["castShape.tail"] = 4,
    ["castSpell.font"] = "pinlineGeneral", ["castSpell.outline"] = "", ["castTime.font"] = "pinlineNumbers",
    ["castTime.outline"] = "", ["castTime.stateInk"] = true,
    ["castWell.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["classLabel.shadow"] = true, gap = 2.5, iconSize = 20,
    ["health.mode"] = "chromatic", ["level.shadow"] = true,
    ["missing.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["name.shadow"] = true,
    ["percent.font"] = "pinlineNumbers", ["percent.outline"] = "", ["percent.shadow"] = true,
    ["percent.source"] = "classdark", ["power.bloom.spread"] = 1,
    ["power.border.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["power.look"] = "E",
    ["power.missing.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["powerText.shadow"] = true,
    ["rail.border.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["rail.border.source"] = "class",
    ["rail.divider.color"] = { 0.3254902, 0.3803922, 0.4039216 }, ["rail.glow.alpha"] = 0.22,
    ["rail.level.custom"] = { 0.9372549, 0.8823529, 0.7607843 },
    ["rail.name.custom"] = { 0.9372549, 0.8823529, 0.7607843 },
    ["rail.well.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["shadow.alpha"] = 0.8, ["swing.cut"] = 4.166667,
    ["swing.splitGap"] = 6.666667, ["swingEdge.on"] = true, ["swingEdge.alpha"] = 0.85, ["swingLabel.show"] = true,
    ["swingMain.pigment"] = { 0.7176471, 0.4901961, 0.2509804 }, ["swingMain.thickness"] = 4.166667,
    ["swingOff.iconSize"] = 6.666667, ["swingOff.pigment"] = { 0.5843137, 0.4509804, 0.7294118 },
    ["swingOff.thickness"] = 3.333333, ["swingRanged.pigment"] = { 0.7176471, 0.4901961, 0.2509804 },
    ["swingRanged.thickness"] = 4.166667, ["swingSeam.color"] = { 0.2313725, 0.2705882, 0.2901961 },
    ["swingSeam.size"] = 1, ["swingTick.on"] = true, ["swingTick.color"] = { 0.9372549, 0.8823529, 0.7607843 }, ["swingTick.size"] = 1.25,
    ["swingTime.show"] = true, ["swingWell.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["t1.shadow"] = true,
    ["t2.shadow"] = true, ["t3.shadow"] = true, ["t4.shadow"] = true,
}

local STORES = {
    arena = {
        arrangement = "stack", ["bloom.alpha"] = 0.25, ["bloom.softness"] = 3, ["bloom.spread"] = 2.5,
        ["border.source"] = "class", ["cast.gap"] = 1.666667, ["cast.width"] = 290, ["castSpell.size"] = 10.41667,
        ["castText.place"] = "below", ["castTime.size"] = 8.75, ["hatch.alpha"] = 0.09, ["health.cut"] = 8,
        ["name.font"] = "pinlineGeneral", ["name.outline"] = "", ["name.size"] = 8.333333,
        ["name.source"] = "classdark", ["percent.size"] = 10, ["power.border.size"] = 1, ["power.cut"] = 0,
        powerHeight = 3.333333, powerWidth = 290, ["rail.border.size"] = 1.25, ["rail.cut"] = 5,
        ["rail.divider.size"] = 1, ["rail.glow.on"] = false, ["rail.height"] = 15,
        ["rail.level.font"] = "AsapCondensed600", ["rail.level.size"] = 10, ["rail.maxWidth"] = 168,
        ["rail.name.font"] = "AsapCondensed600", ["rail.name.size"] = 10, ["shadow.softness"] = 3,
        ["shadow.y"] = -2, ["swing.gap"] = 1.666667, ["swing.width"] = 290,
    },
    chat = {
        ["window.body.alpha"] = 0.8, ["window.body.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["window.border.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["window.border.size"] = 1.25,
        ["window.border.source"] = "class", ["window.gap"] = 3, ["window.rail.alpha"] = 1,
        ["window.rail.color"] = { 0.08235294, 0.09019608, 0.09803922 }, ["window.shadow.alpha"] = 0.65,
        ["window.shadow.color"] = { 0, 0, 0 }, ["window.shadow.softness"] = 3, ["window.shadow.x"] = 0,
        ["window.shadow.y"] = -3,
    },
    focus = {
        arrangement = "stack", ["bloom.alpha"] = 0.25, ["bloom.softness"] = 3, ["bloom.spread"] = 2.5,
        ["border.source"] = "class", ["cast.gap"] = 2.5, ["cast.height"] = 12.5, ["cast.width"] = 290,
        ["castSpell.size"] = 7.5, ["castTime.size"] = 7.5, ["hatch.alpha"] = 0.09, ["health.cut"] = 8,
        ["name.font"] = "pinlineGeneral", ["name.outline"] = "", ["name.size"] = 8.333333,
        ["name.source"] = "classdark", ["percent.size"] = 10, ["power.border.size"] = 1, ["power.cut"] = 0,
        powerHeight = 3.333333, powerWidth = 290, ["rail.border.size"] = 1.25, ["rail.cut"] = 5,
        ["rail.divider.size"] = 1, ["rail.glow.on"] = false, ["rail.height"] = 15,
        ["rail.level.font"] = "AsapCondensed600", ["rail.level.size"] = 10, ["rail.maxWidth"] = 168,
        ["rail.name.font"] = "AsapCondensed600", ["rail.name.size"] = 10, ["shadow.softness"] = 3,
        ["shadow.y"] = -2, ["swing.gap"] = 1.666667, ["swing.width"] = 290,
    },
    focustarget = {
        arrangement = "stack", ["bloom.alpha"] = 0.25, ["bloom.softness"] = 3, ["bloom.spread"] = 2.5,
        ["border.source"] = "class", ["cast.gap"] = 1.666667, ["cast.width"] = 290, ["castSpell.size"] = 10.41667,
        ["castText.place"] = "below", ["castTime.size"] = 8.75, h = 17.5, ["hatch.alpha"] = 0.09, ["health.cut"] = 7,
        ["name.font"] = "pinlineGeneral", ["name.outline"] = "", ["name.size"] = 9.166667, ["name.source"] = "classdark",
        ["percent.size"] = 8.4, ["power.border.size"] = 1, ["power.cut"] = 0, powerHeight = 3.333333,
        powerWidth = 290, ["rail.border.size"] = 1.25, ["rail.cut"] = 5, ["rail.glow.on"] = false,
        ["rail.height"] = 15, ["rail.level.font"] = "AsapCondensed600", ["rail.level.size"] = 15,
        ["rail.maxWidth"] = 115, ["rail.name.font"] = "AsapCondensed600", ["rail.name.size"] = 10, ["rail.on"] = true,
        ["shadow.softness"] = 3, ["shadow.y"] = -2, ["swing.gap"] = 1.666667, ["swing.width"] = 290, w = 113.3333,
    },
    general = {
        ["cast.bloomColor"] = { 0.7764706, 0.6078431, 0.2901961 }, ["cast.bloomOpacity"] = 0.24,
        ["cast.channelEnd"] = { 0.8823529, 0.9647059, 0.9686275 },
        ["cast.channelMiddle"] = { 0.5686275, 0.7215686, 0.7686275 },
        ["cast.channelStart"] = { 0.3176471, 0.4196078, 0.4666667 },
        ["cast.completedEnd"] = { 0.654902, 0.9137255, 0.7372549 },
        ["cast.completedMiddle"] = { 0.254902, 0.6, 0.4039216 },
        ["cast.completedStart"] = { 0.1411765, 0.4235294, 0.2980392 },
        ["cast.edgeColor"] = { 0.972549, 0.8901961, 0.6705882 }, ["cast.edgeOpacity"] = 0.95,
        ["cast.edgeSize"] = 1.5, ["cast.faultOpacity"] = 1, ["cast.fillEnd"] = { 0.972549, 0.8901961, 0.6705882 },
        ["cast.fillMiddle"] = { 0.7764706, 0.6078431, 0.2901961 },
        ["cast.fillStart"] = { 0.5333333, 0.3960784, 0.172549 },
        ["cast.glowColor"] = { 0.972549, 0.8901961, 0.6705882 }, ["cast.glowOpacity"] = 0.65,
        ["cast.interruptedEnd"] = { 0.9686275, 0.5843137, 0.5098039 },
        ["cast.interruptedMiddle"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["cast.interruptedStart"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["cast.protectedEnd"] = { 0.6666667, 0.7176471, 0.7490196 },
        ["cast.protectedMiddle"] = { 0.4078431, 0.4627451, 0.4980392 },
        ["cast.protectedStart"] = { 0.2313725, 0.2666667, 0.2941176 },
        ["cast.rimColor"] = { 0.7764706, 0.6078431, 0.2901961 }, ["cast.rimOpacity"] = 0.85,
        ["cast.rimSize"] = 1.25, ["cast.shadowOpacity"] = 0.65,
        ["cast.spellColor"] = { 0.9372549, 0.8823529, 0.7607843 }, ["cast.spellSize"] = 10.41667,
        ["cast.timeColor"] = { 0.972549, 0.8901961, 0.6705882 }, ["cast.timeSize"] = 8.75,
        ["cast.track"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["panel.borderColor"] = { 0.2039216, 0.2431373, 0.2509804 }, ["panel.borderSize"] = 1.25,
        ["panel.borderSource"] = "class", ["panel.ground"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["panel.groundOpacity"] = 0.8, ["panel.shadowColor"] = { 0, 0, 0 }, ["panel.shadowOpacity"] = 0.65,
        ["text.color"] = { 0.9372549, 0.8823529, 0.7607843 }, ["text.name"] = 15,
        ["text.body"] = 12, ["text.heading"] = 11, ["text.number"] = 12, ["unit.bloom"] = 0.55,
        ["unit.healthBorderWidth"] = 1.5, ["unit.healthShadowAlpha"] = 0.8,
        ["unit.healthWell"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["unit.powerTrack"] = { 0.1019608, 0.1254902, 0.1333333 }, ["unit.texture"] = "grain",
    },
    meter = {
        ["body.alpha"] = 0.8, ["body.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["border.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["border.size"] = 1.25,
        ["border.source"] = "class", ["shadow.alpha"] = 0.65, ["shadow.color"] = { 0, 0, 0 },
        ["shadow.softness"] = 3, w = 300, h = 181, pad = 6, outline = "", titleCase = "upper",
    },
    party = {
        ["aggro.offset"] = 2.5, ["auraEdge.color"] = { 0.2039216, 0.2431373, 0.2509804 }, bevel = 7,
        ["bloom.alpha"] = 0.55, ["buff.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["cast.gap"] = 2,
        ["cast.height"] = 6, ["castBloom.alpha"] = 0.24, ["castBloom.custom"] = { 0.7764706, 0.6078431, 0.2901961 },
        ["castChannel.color1"] = { 0.3176471, 0.4196078, 0.4666667 },
        ["castChannel.color2"] = { 0.5686275, 0.7215686, 0.7686275 },
        ["castChannel.color3"] = { 0.8823529, 0.9647059, 0.9686275 },
        ["castCompleted.color1"] = { 0.1411765, 0.4235294, 0.2980392 },
        ["castCompleted.color2"] = { 0.254902, 0.6, 0.4039216 },
        ["castCompleted.color3"] = { 0.654902, 0.9137255, 0.7372549 }, ["castEdge.alpha"] = 0.95,
        ["castEdge.custom"] = { 0.972549, 0.8901961, 0.6705882 }, ["castEdge.source"] = "state",
        ["castFault.alpha"] = 1, ["castGlow.alpha"] = 0.65,
        ["castGlow.custom"] = { 0.972549, 0.8901961, 0.6705882 },
        ["castInterrupted.color1"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["castInterrupted.color2"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["castInterrupted.color3"] = { 0.9686275, 0.5843137, 0.5098039 },
        ["castNormal.color1"] = { 0.5333333, 0.3960784, 0.172549 },
        ["castNormal.color2"] = { 0.7764706, 0.6078431, 0.2901961 },
        ["castNormal.color3"] = { 0.972549, 0.8901961, 0.6705882 },
        ["castProtected.color1"] = { 0.2313725, 0.2666667, 0.2941176 },
        ["castProtected.color2"] = { 0.4078431, 0.4627451, 0.4980392 },
        ["castProtected.color3"] = { 0.6666667, 0.7176471, 0.7490196 }, ["castRim.alpha"] = 0.85,
        ["castRim.custom"] = { 0.7764706, 0.6078431, 0.2901961 }, ["castRim.source"] = "state",
        ["castShadow.alpha"] = 0.65, ["castSpell.custom"] = { 0.9372549, 0.8823529, 0.7607843 },
        ["castTime.custom"] = { 0.9372549, 0.8823529, 0.7607843 },
        ["castWell.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["debuff.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["fill.grain"] = 0.065, fillFrom = "right",
        lean = "top", ["mark.offset"] = 5.25, ["percent.color"] = { 1, 0.9568627, 0.8745098 },
        ["percent.size"] = 14, ["percent.shadow"] = true, ["percent.source"] = "classdark", ["percent.x"] = 7,
        ["private.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["rail.divider.color"] = { 0.3254902, 0.3803922, 0.4039216 }, ["rail.divider.size"] = 1,
        ["rail.level.color"] = { 0.9372549, 0.8823529, 0.7607843 },
        ["rail.name.color"] = { 0.9372549, 0.8823529, 0.7607843 }, ["rail.name.size"] = 11,
        ["rail.rim.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["rail.rim.size"] = 1.25,
        ["rail.rim.source"] = "class", ["rail.well.color"] = { 0.1019608, 0.1254902, 0.1333333 }, railHeight = 16,
        ["rim.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["rim.size"] = 1.5, ["rim.source"] = "class",
        ["shadow.alpha"] = 0.8, spacing = 10, ["state.color"] = { 1, 0.9568627, 0.8745098 },
        ["state.dead.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["state.ghost.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["state.offline.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["state.size"] = 14, ["strip.alpha"] = 0.85,
        ["strip.color"] = { 0.2039216, 0.2431373, 0.2509804 },
        ["strip.fill.from"] = { 0.007843137, 0.5176471, 0.7803922 },
        ["strip.fill.to"] = { 0.2196078, 0.7411765, 0.972549 }, ["strip.size"] = 1, ["strip.source"] = "resource",
        ["strip.well.color"] = { 0.1019608, 0.1254902, 0.1333333 }, stripGap = 3, stripHeight = 5,
        ["underline.alpha"] = 0.78, ["well.color"] = { 0.1019608, 0.1254902, 0.1333333 },
    },
    pet = {
        arrangement = "stack", ["bloom.alpha"] = 0.0625, ["bloom.softness"] = 3, ["bloom.spread"] = 2.5,
        ["cast.gap"] = 1.666667, ["cast.width"] = 290, ["castSpell.size"] = 10.41667, ["castText.place"] = "below",
        ["castTime.size"] = 8.75, ["happiness.size"] = 14, ["happiness.unhappy"] = { 0.9372549, 0.3843137, 0.3215686 },
        ["happiness.content"] = { 0.9137255, 0.7647059, 0.3607843 }, ["happiness.happy"] = { 0.4392157, 0.827451, 0.5960784 },
        ["hatch.alpha"] = 0.09, ["health.cut"] = 0, ["name.font"] = "pinlineGeneral",
        ["name.outline"] = "", ["name.size"] = 8.333333, ["name.source"] = "classdark", ["percent.size"] = 9.6,
        ["power.border.size"] = 1, ["power.cut"] = 0, powerHeight = 3.333333, powerWidth = 290,
        ["rail.border.size"] = 1.5, ["rail.cut"] = 6, ["rail.divider.size"] = 1, ["rail.height"] = 21,
        ["rail.maxWidth"] = 95, ["rail.name.size"] = 15, ["shadow.softness"] = 3, ["shadow.y"] = -2,
        ["swing.gap"] = 1.666667, ["swing.width"] = 290,
    },
    player = {
        arrangement = "row", ["bloom.alpha"] = 0.55, ["border.source"] = "class", ["cast.gap"] = 2.5,
        ["cast.height"] = 11.66667, ["cast.width"] = 165, ["castSpell.size"] = 10.41667,
        ["castText.place"] = "below", ["castTime.size"] = 8.75, ["glow.strength"] = 75, h = 25,
        ["health.cut"] = 10, healthText = "fullmax", ["identity.kind"] = "underline", ["percent.size"] = 17.5,
        ["power.bloom.alpha"] = 0.3, ["power.border.alpha"] = 0.85, ["power.border.size"] = 1.25,
        ["power.border.source"] = "end", ["power.cut"] = 5, ["power.shadow.alpha"] = 0.65,
        ["power.texture.kind"] = "grain", powerWidth = 135, ["rail.border.size"] = 1.5, ["rail.cut"] = 6,
        ["rail.divider.size"] = 1, ["rail.height"] = 21, ["rail.maxWidth"] = 178, ["rail.name.size"] = 15,
        ["swing.gap"] = 3.333333, ["swing.width"] = 135, ["texture.kind"] = "grain", w = 306.6667,
    },
    raid = {
        ["auraEdge.color"] = { 0.2039216, 0.2431373, 0.2509804 }, bevel = 5, ["bloom.alpha"] = 0.32,
        ["buff.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["debuff.color"] = { 0.1019608, 0.1254902, 0.1333333 }, ["fill.grain"] = 0.09, fillFrom = "right",
        lean = "top", ["name.shadow"] = true, ["name.source"] = "classdark", ["percent.shadow"] = true, ["percent.color"] = { 1, 0.9568627, 0.8745098 },
        ["percent.source"] = "classdark", ["private.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["rim.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["rim.size"] = 1.25, ["rim.source"] = "class",
        ["state.color"] = { 1, 0.9568627, 0.8745098 }, ["state.dead.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["state.ghost.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["state.offline.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["strip.fill.from"] = { 0.007843137, 0.5176471, 0.7803922 },
        ["strip.fill.to"] = { 0.2196078, 0.7411765, 0.972549 },
        ["strip.well.color"] = { 0.0627451, 0.07843137, 0.08627451 }, ["underline.alpha"] = 0.78,
        ["well.color"] = { 0.1019608, 0.1254902, 0.1333333 },
    },
    target = {
        arrangement = "row", ["bloom.alpha"] = 0.55, ["border.source"] = "class", ["cast.gap"] = 2.5,
        ["cast.height"] = 11.66667, ["cast.width"] = 165, ["castSpell.size"] = 10.41667,
        ["castText.place"] = "below", ["castTime.size"] = 8.75, ["glow.strength"] = 75, h = 25,
        ["health.cut"] = 10, healthText = "fullmax", ["identity.kind"] = "underline", ["percent.size"] = 17.5,
        ["power.bloom.alpha"] = 0.3, ["power.border.alpha"] = 0.85, ["power.border.size"] = 1.25,
        ["power.border.source"] = "end", ["power.cut"] = 5, ["power.shadow.alpha"] = 0.65,
        ["power.texture.kind"] = "grain", powerWidth = 135, ["rail.border.size"] = 1.5, ["rail.cut"] = 6,
        ["rail.crest.size"] = 21,
        ["rail.divider.size"] = 1, ["rail.height"] = 21, ["rail.maxWidth"] = 178, ["rail.name.size"] = 15,
        showAmount = false, ["swing.gap"] = 3.333333, ["swing.width"] = 135, ["texture.kind"] = "grain",
        w = 306.6667,
    },
    targettarget = {
        arrangement = "stack", ["bloom.alpha"] = 0.25, ["bloom.softness"] = 3, ["bloom.spread"] = 2.5,
        ["border.source"] = "class", ["cast.gap"] = 1.666667, ["cast.width"] = 290, ["castSpell.size"] = 10.41667,
        ["castText.place"] = "below", ["castTime.size"] = 8.75, h = 17.5, ["hatch.alpha"] = 0.09, ["health.cut"] = 7,
        ["name.font"] = "pinlineGeneral", ["name.outline"] = "", ["name.size"] = 9.166667, ["name.source"] = "classdark",
        ["percent.size"] = 8.4, ["power.border.size"] = 1, ["power.cut"] = 0, powerHeight = 3.333333,
        powerWidth = 290, ["rail.border.size"] = 1.25, ["rail.cut"] = 5, ["rail.glow.on"] = false,
        ["rail.height"] = 15, ["rail.level.font"] = "AsapCondensed600", ["rail.level.size"] = 15,
        ["rail.maxWidth"] = 115, ["rail.name.font"] = "AsapCondensed600", ["rail.name.size"] = 10, ["rail.on"] = true,
        ["shadow.softness"] = 3, ["shadow.y"] = -2, ["swing.gap"] = 1.666667, ["swing.width"] = 290, w = 113.3333,
    },
    threat = {
        ["body.alpha"] = 0.8, ["body.color"] = { 0.1019608, 0.1254902, 0.1333333 },
        ["border.color"] = { 0.2039216, 0.2431373, 0.2509804 }, ["border.size"] = 1.25,
        ["border.source"] = "class", ["shadow.alpha"] = 0.65, ["shadow.color"] = { 0, 0, 0 },
        ["shadow.softness"] = 3, ["tab.color"] = { 0.1019608, 0.1254902, 0.1333333 }, w = 240, pad = 6, outline = "", titleCase = "upper",
    },
    xp = {
        bloom = true, borderColor = "class", borderCustom = { 0.2039216, 0.2431373, 0.2509804 }, borderSize = 1.75,
        ticks = true, trackColor = { 0.1019608, 0.1254902, 0.1333333 },
    },
}
for _, id in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "arena" }) do
    STORES[id] = setmetatable(STORES[id] or {}, { __index = UNIT })
end
STORES.raid10, STORES.raid20 = STORES.raid, STORES.raid
Former.MODULE, Former.UNIT, Former.STORES = MODULE, UNIT, STORES

-- Each source that ships on custom and did not, with its color. A color left behind under that former source was
-- not on the screen, so it goes with the source.
local LEFT = {
    borderSource = "borderColor", buttonEdgeSource = "buttonEdgeColor", buttonPrimarySource = "buttonPrimaryColor",
    mapBorderColor = "mapBorderCustom", stripBorderColor = "stripBorderCustom", borderColor = "borderCustom",
    ["border.source"] = "border.color", ["window.border.source"] = "window.border.color",
    ["power.border.source"] = "power.border.color", ["rail.border.source"] = "rail.border.color",
    ["rim.source"] = "rim.color", ["rail.rim.source"] = "rail.rim.color", ["strip.source"] = "strip.color",
    ["castRim.source"] = "castRim.custom", ["castEdge.source"] = "castEdge.custom",
    ["panel.borderSource"] = "panel.borderColor",
}

-- These gave way to a color the player set, so they hid one only while stored.
local STORED = { ["name.source"] = "name.color", ["percent.source"] = "percent.color", ["castTime.stateInk"] = "castTime.custom" }

local secret = rawget(_G, "issecretvalue") or function() return false end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

-- The saved settings hold 16 digits and the tables above 7.
local function near(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-5 end
    return a == b
end

-- Whether v is the former default was. now is the default Daylight UI fills a color's missing parts from.
local function former(v, was, now)
    if type(v) ~= "table" or type(was) ~= "table" then return near(v, was) end
    for i, part in pairs(was) do
        if v[i] ~= nil and not near(v[i], part) and not (now and near(v[i], now[i])) then return false end
    end
    return true
end

-- Drops the colors of t that its former sources hid. base: the settings t's missing ones read, if any.
local function dropLeft(t, was, now, base)
    local function drop(source, color, stored)
        local v = rawget(t, source)
        if type(v) == "nil" and base then v = rawget(base, source) end
        if was[source] == nil or type(rawget(t, color)) == "nil" or secret(v) then return end
        if v == was[source] or v == nil and not stored then rawset(t, color, copy(now(color))) end
    end
    for source, color in pairs(LEFT) do drop(source, color) end
    for source, color in pairs(STORED) do drop(source, color, true) end
    if was.edgeCustom or was.edgeColor then drop("edgeSource", was.edgeCustom and "edgeCustom" or "edgeColor") end
end

-- Brings t up to date. was[k] is a key's former default, now(k) the default it is filled with, if any.
-- base: the settings t's missing ones read, if any.
local function bring(t, was, now, base)
    dropLeft(t, was, now, base)
    local keys = {}
    for k in next, t do keys[#keys + 1] = k end
    for _, k in ipairs(keys) do
        local v, old = rawget(t, k), was[k]
        if old ~= nil and not secret(v) then
            local new = now(k)
            if former(v, old, new) then
                rawset(t, k, copy(new))
            elseif type(v) == "table" and type(old) == "table" then
                for i, part in pairs(old) do
                    if v[i] == nil or new and near(v[i], new[i]) then v[i] = part end
                end
            end
        end
    end
end

-- Whether v is what setting k of a family shipped with before the comic look. now: what it ships with today.
function Former.Shipped(family, k, v, now)
    local was = MODULE[family] and MODULE[family][k]
    if was == nil then return ns.Layout.Alike(v, now) end
    return former(v, was)
end

local function none() end

-- The health amount stood above the bar and stands on it now, so an amount the player placed gets the
-- offsets that keep it there: its former places less the present ones (Player.TEXT_V2), in units. The
-- body's ends slant further in than they did, so it comes no nearer to one than the present place.
local AMOUNT = { inset = 34, base = -10 }

local function keepAmount(t)
    local align, x, y = rawget(t, "amount.align"), rawget(t, "amount.x"), rawget(t, "amount.y")
    if secret(align) or secret(x) or secret(y) or rawget(t, "architecture") == "porcelain" then return end
    if align == nil and x == nil and y == nil then return end
    if align == nil then rawset(t, "amount.align", "RIGHT") end
    local now, side = ns.Player.TEXT_V2.amount, align == "LEFT" and 1 or align == "CENTER" and 0 or -1
    x = (x or 0) + side * (AMOUNT.inset - now.inset) / ns.Player.REF
    rawset(t, "amount.x", side == 0 and x or side * math.max(0, side * x))
    rawset(t, "amount.y", (y or 0) + (now.base - AMOUNT.base) / ns.Player.REF)
end

-- == Defaults only a new player gets ==
--
-- What PenUltimate UI starts with changed, and Daylight UI saves no value that equals its default. So a profile from
-- before the change gets the earlier default written down where it holds nothing, and looks as it did. The mark,
-- settings.start, is saved with the settings.

local START, EARLIER = 1, 0       -- settings.start: a new player's, and one from before
local PL, OFF = ns.Style.PLATES, { enabled = false }
local BEFORE = {
    actionbars = OFF, arena = OFF, buffs = OFF, focus = OFF, party = OFF, pet = OFF,
    player = OFF, raid = OFF, target = OFF, targettarget = OFF, tooltips = OFF, totems = OFF, windows = OFF,
    minimap = { enabled = false, gap = 6, size = 250, textSize = 12 },
    plates = { enabled = false, target = { ghostAlpha = PL.ghost.alpha, ghostColor = PL.ghost.color,
        questColor = PL.quest, questSource = "daylight" } },
}

-- Whether t holds anything but the schema marks a profile gets when Daylight UI builds it.
local function used(t)
    for k, v in next, t do
        if k ~= "schema" and (type(v) ~= "table" or secret(v) or used(v)) then return true end
    end
    return false
end

-- under: the settings t's missing ones read, if any.
local function keep(t, was, under)
    for k, v in next, was do
        local have = rawget(t, k)
        if type(v) == "table" and v[1] == nil then
            if type(have) == "nil" then
                have = {}
                rawset(t, k, have)
            end
            if type(have) == "table" and not secret(have) then keep(have, v, t) end
        elseif type(have) == "nil" and not (under and type(rawget(under, k)) ~= "nil") then
            rawset(t, k, copy(v))
        end
    end
end

-- settings: PenUltimate UI's in one profile, as saved, before any default is filled in.
function Former.Keep(settings)
    if type(settings) ~= "table" or secret(settings) or rawget(settings, "start") ~= nil or not used(settings) then return end
    for family, was in next, BEFORE do
        local t = rawget(settings, family)
        if type(t) == "nil" then
            t = {}
            rawset(settings, family, t)
        end
        if type(t) == "table" and not secret(t) then keep(t, was) end
    end
    rawset(settings, "start", EARLIER)
end

-- Whether settings, PenUltimate UI's in one profile, are marked as a new player's.
function Former.New(settings) return rawget(settings, "start") == START end

-- Whether settings have family's switch off. Nil saved is its default, on for the group frames.
local function off(settings, family)
    local t = rawget(settings, family)
    return type(t) == "table" and not secret(t) and rawget(t, "enabled") == false
end

-- Healer Mana came on by default after the group frames did. A profile with both of those off keeps it off, looked at
-- once, before any default is filled in. The mark, settings.healers, is saved with the settings.
local function healers(settings)
    if rawget(settings, "start") == nil or rawget(settings, "healers") == 1 then return end
    rawset(settings, "healers", 1)
    if off(settings, "party") and off(settings, "raid") then
        local t = rawget(settings, "healerMana")
        if type(t) == "nil" then
            t = {}
            rawset(settings, "healerMana", t)
        end
        if type(t) == "table" and not secret(t) then keep(t, OFF) end
    end
end

-- The first body, cast bar and power bar are gone from the settings window, whose controls do not reach them. A frame that
-- had one takes the present one, once for each profile; what it had is kept in its store's retired. A power strip of
-- another look keeps it: the controls work on every strip. The mark, settings.looks, is saved with the settings.
local RETIRED = { "architecture", "cast.look", "power.look" }

local function retire(t)
    for _, k in ipairs(RETIRED) do
        if not secret(rawget(t, k)) and rawget(t, k) == "porcelain" then
            local kept = rawget(t, "retired")
            kept = type(kept) == "table" and kept or {}
            kept[k] = "porcelain"
            rawset(t, "retired", kept)
            rawset(t, k, nil)
        end
    end
end

local function looks(settings)
    if rawget(settings, "looks") == 1 then return end
    local all = rawget(settings, "instances")
    for _, t in next, type(all) == "table" and not secret(all) and all or {} do
        if type(t) == "table" and not secret(t) then retire(t) end
    end
    rawset(settings, "looks", 1)
end

-- settings: PenUltimate UI's in one profile. The mark, settings.comic, is saved with them.
function Former.Bring(settings)
    if type(settings) ~= "table" or secret(settings) then return end
    if rawget(settings, "start") == nil then rawset(settings, "start", START) end
    healers(settings)
    looks(settings)
    if rawget(settings, "comic") == 1 then return end

    -- A nameplate set reads the plates' own source, so it goes first.

    local plates = rawget(settings, "plates")
    plates = type(plates) == "table" and not secret(plates) and plates or {}
    for _, set in ipairs(ns.Plates.SETS) do
        local t = rawget(plates, set)
        if type(t) == "table" and not secret(t) then bring(t, MODULE.plates, none, plates) end
    end
    for family, was in pairs(MODULE) do
        local t = rawget(settings, family)
        if type(t) == "table" and not secret(t) then
            bring(t, was, function(k)
                if not ns.Links.Of(family, k) then return ns.DEFAULTS[family][k] end
            end)
        end
    end
    local all = rawget(settings, "instances")
    for id, t in next, type(all) == "table" and not secret(all) and all or {} do
        local was = type(id) == "string" and (STORES[id] or id:find("^meter_") and STORES.meter)
        if was and type(t) == "table" and not secret(t) then
            if id == "player" or id == "target" then keepAmount(t) end
            bring(t, was, none)
        end
    end
    rawset(settings, "comic", 1)
end

local function part(p)
    local mods = type(p) == "table" and not secret(p) and rawget(p, "modules")
    return type(mods) == "table" and not secret(mods) and rawget(mods, "PenUltimateUI") or nil
end

-- A profile Daylight UI builds, before it fills the defaults (Daylight.OnProfileBuilt).
function Former.Upgrade(p)
    local settings = part(p)
    Former.Keep(settings)
    Former.Bring(settings)
end

-- A profile saved under the addon's old name gets the new one before anything here or later reads it.

ns.Renamed.Upgrading = ns.Daylight.OnProfileBuilt(ns.Renamed.Bring)
Former.Upgrading = ns.Daylight.OnProfileBuilt(Former.Upgrade)

-- Every saved profile, before Options.lua registers the defaults Daylight UI fills them with.
-- Former.earlier: whether any of them is from before, so this account's player is not new.
local saved = rawget(_G, "DaylightUIDB")
for _, p in next, type(saved) == "table" and type(saved.profileData) == "table" and saved.profileData or {} do
    local settings = part(p)
    Former.Keep(settings)
    if type(settings) == "table" and not secret(settings) then
        healers(settings)
        if rawget(settings, "start") == EARLIER then Former.earlier = true end
    end
end
