-- Composition: runs the junction pipeline on one plain parameter table and caches each
-- stage, so an art change skips Resolve and Relate. It depends on no Daylight UI frame
-- discovery and attaches to no live frame; the Junction Lab and the tests drive it.

local _, ns = ...
if not ns.ready then return end

local Geometry = ns.Geometry
local Recipe = ns.Recipes.Junction

local Compose = {}
ns.Compose = Compose

local floor, sort = math.floor, table.sort

-- ------------------------------------------------------------------------------------
-- Tables.

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

-- base with over's keys laid on top, one level deep, as a new table.
local function merge(base, over)
    local out = copy(base) or {}
    for k, v in pairs(over or {}) do out[k] = copy(v) end
    return out
end

-- A canonical string for a plain table: sorted keys, fixed number format. Equal tables
-- give equal strings, whatever order their keys went in.
function Compose.Canon(v)
    local t = type(v)
    if t == "number" then
        if v == floor(v) and v > -1e15 and v < 1e15 then return ("%d"):format(v) end
        return ("%.6g"):format(v)
    elseif t == "string" then
        return ("%q"):format(v)
    elseif t == "boolean" then
        return v and "true" or "false"
    elseif t ~= "table" then
        return "nil"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    sort(keys, function(a, b)
        if type(a) == type(b) then return a < b end
        return type(a) == "number"
    end)
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = Compose.Canon(k) .. "=" .. Compose.Canon(v[k]) end
    return "{" .. table.concat(parts, ",") .. "}"
end

-- The full default parameters, from the recipe.
function Compose.Defaults()
    return {
        config = copy(Recipe.config),
        art = copy(Recipe.art),
        style = Recipe.style,
        collective = copy(Recipe.collective),
        reserve = Recipe.reserve,
    }
end

-- ------------------------------------------------------------------------------------
-- Measuring live regions (never called by Run).

-- entries: { id, region, frame, role, ... }. Each region is read through
-- Geometry.ScreenRect and each edge rounded to a whole pixel, y down. A region that cannot
-- be read gives no rect; its frame, when readable, is the safe fallback.
function Compose.Measure(entries)
    local function rectOf(region)
        if not region then return nil end
        local l, r, t, b = Geometry.ScreenRect(region)
        if not l then return nil end
        local function px(n) return floor(n + 0.5) end
        return { l = px(l), t = -px(t), r = px(r), b = -px(b) }
    end
    local out = {}
    for _, e in ipairs(entries) do
        local c = {}
        for k, v in pairs(e) do
            if k ~= "region" and k ~= "frame" then c[k] = v end
        end
        c.rect = rectOf(e.region)
        c.frame = rectOf(e.frame)
        if c.visible == nil and e.region and e.region.IsVisible then c.visible = e.region:IsVisible() and true or false end
        out[#out + 1] = c
    end
    return out
end

-- ------------------------------------------------------------------------------------
-- Preparing the components.

local function groupOf(cfgGroups, comp)
    local g = cfgGroups[comp.id]
    if g == false then return nil end
    if g ~= nil then return g end
    if comp.group == false then return nil end
    if comp.group ~= nil then return comp.group end
    return Recipe.groups[comp.id]
end

-- Visible components with a safe rect. A nil bar rect falls back to the frame rect and
-- draws standalone; with neither readable the component is omitted. Never guessed.
local function prepare(params, hiddenTiles)
    local Junction = ns.Junction
    local comps, omitted = {}, {}
    for _, c in ipairs(params.components or {}) do
        if c.visible ~= false and not hiddenTiles[c.id] then
            local rect, ref, unreadable = c.rect, c.ref or "bar", nil
            if not Junction.Readable(rect) then
                rect, ref, unreadable = c.frame, "frame", true
                if not Junction.Readable(rect) then rect = nil end
            end
            if rect then
                comps[#comps + 1] = {
                    id = c.id, role = c.role, unit = c.unit, ref = ref, unreadable = unreadable,
                    rect = { l = rect.l, t = rect.t, r = rect.r, b = rect.b },
                    reserve = copy(c.reserve == nil and (params.reserve or Recipe.reserve) or c.reserve),
                    edges = copy(c.edges),
                }
            else
                omitted[#omitted + 1] = { id = c.id, reason = "unreadable" }
            end
        end
    end
    sort(comps, function(a, b) return a.id < b.id end)
    sort(omitted, function(a, b) return a.id < b.id end)
    return comps, omitted
end

local function relationConfig(params, comps, quiet)
    local cfg = merge(Recipe.config, params.config)
    local given = (params.config and params.config.groups) or {}
    local raw = {}
    for _, c in ipairs(params.components or {}) do raw[c.id] = c end
    local groups = {}
    for _, c in ipairs(comps) do groups[c.id] = groupOf(given, raw[c.id] or c) end
    cfg.groups = groups
    cfg.quiet = quiet
    return cfg
end

local function artParams(params)
    local art = merge(Recipe.art, params.art)
    art.ladder = copy((params.art and params.art.ladder) or Recipe.ladder)
    return art
end

-- ------------------------------------------------------------------------------------
-- The collective: each visible tile is one component around its members.

local function collectivePlan(params, art)
    local coll = params.collective
    if not coll or coll.on == false then return nil end
    local opts = merge(Recipe.collective, coll)
    local hidden, byId = {}, {}
    for _, c in ipairs(params.components or {}) do byId[c.id] = c end
    local tiles = {}
    for _, tile in ipairs(coll.tiles or {}) do
        if tile.visible == false then
            for _, m in ipairs(tile.members or {}) do hidden[m] = true end
            for _, m in ipairs(tile.extra or {}) do hidden[m] = true end
        else
            tiles[#tiles + 1] = tile
        end
    end
    local Junction = ns.Junction
    local comps = {}
    for _, tile in ipairs(tiles) do
        local env = Junction.Readable(tile.rect) and copy(tile.rect) or nil
        if not env then
            for _, m in ipairs(tile.members or {}) do
                local c = byId[m]
                if c and c.visible ~= false and c.role ~= "cast" and Junction.Readable(c.rect) then
                    env = env and Junction.Union(env, c.rect) or copy(c.rect)
                end
            end
        end
        if env and opts.envelope == "expanded" then
            for _, m in ipairs(tile.extra or {}) do
                local c = byId[m]
                if c and c.visible ~= false and c.role ~= "cast" and Junction.Readable(c.rect) then
                    env = Junction.Union(env, c.rect)
                end
            end
        end
        if env then
            comps[#comps + 1] = { id = tile.id, role = "tile", rect = { l = env.l, t = env.t, r = env.r, b = env.b },
                                  reserve = opts.reserve, members = tile.members }
        end
    end
    sort(comps, function(a, b) return a.id < b.id end)
    local groups = {}
    for _, c in ipairs(comps) do groups[c.id] = opts.id or "collective" end
    local cfg = merge(Recipe.config, params.config)
    cfg.groups, cfg.rank = groups, { "tile" }
    cfg.maxGap = { mode = "fixed", px = opts.spacing or 0 }
    cfg.participate, cfg.standalone, cfg.decorate, cfg.quiet = nil, nil, nil, nil
    return { id = opts.id or "collective", comps = comps, cfg = cfg, hidden = hidden, quietMembers = opts.quietMembers ~= false,
             envelope = opts.envelope }
end

-- Member edges that lie on their tile's envelope go quiet while the collective draws.
local function quietEdges(plan, comps)
    if not plan or not plan.quietMembers then return nil end
    local at = {}
    for _, c in ipairs(comps) do at[c.id] = c end
    local quiet = {}
    for _, tile in ipairs(plan.comps) do
        local env = tile.rect
        for _, m in ipairs(tile.members or {}) do
            local c = at[m]
            if c then
                local r = c.rect
                quiet[m] = { top = r.t == env.t or nil, bottom = r.b == env.b or nil,
                             left = r.l == env.l or nil, right = r.r == env.r or nil }
            end
        end
    end
    return quiet
end

-- ------------------------------------------------------------------------------------
-- The pipeline.

-- Style stage: the collective first, then the members, which take the collective's art
-- as exclusions so the two passes never draw the same region.
local function styleStage(result, params, art)
    local Styles = ns.Styles
    local style = params.style or Recipe.style
    local space = params.space or {}
    local exclude = {}
    for _, e in ipairs(space.exclude or {}) do exclude[#exclude + 1] = e end
    local list, levels = { mode = art.color or "neutral", roles = {}, units = {} }, {}
    local coll = result.collective
    if coll then
        local bodies = {}
        for _, c in ipairs(result.model.comps) do bodies[#bodies + 1] = c.rect end
        local clist, clevels = Styles.Run(style, coll.related, { exclude = exclude, avail = space.avail, blockers = bodies },
            art, { host = coll.id })
        coll.list, coll.levels = clist, clevels
        for _, it in ipairs(clist) do
            list[#list + 1] = it
            exclude[#exclude + 1] = { l = it.x, t = it.y, r = it.x + it.w, b = it.y + it.h, kind = "collective" }
        end
        for k, v in pairs(clist.roles) do list.roles[k] = v end
        for k, v in pairs(clevels) do levels[k] = v end
    end
    local mlist, mlevels = Styles.Run(style, result.related, { exclude = exclude, avail = space.avail }, art, {})
    for _, it in ipairs(mlist) do list[#list + 1] = it end
    for k, v in pairs(mlist.roles) do list.roles[k] = v end
    for k, v in pairs(mlist.units) do list.units[k] = v end
    for k, v in pairs(mlevels) do levels[k] = v end
    result.list, result.levels = list, levels
end

local function stats(result, ran)
    result.stats = {
        candidates = #result.model.candidates,
        contacts = #result.related.contacts,
        rejections = #result.related.rejections,
        items = #result.list,
        ran = ran,
    }
    return result
end

-- Runs the pipeline. params: { components, config, space, style, art, collective,
-- reserve }. prev, the last result, lets unchanged stages reuse their output.
-- Returns { model, related, list, levels, stats, omitted, collective, sig }.
function Compose.Run(params, prev)
    local Junction = ns.Junction
    local art = artParams(params)
    local plan = collectivePlan(params, art)
    local comps, omitted = prepare(params, plan and plan.hidden or {})
    local quiet = quietEdges(plan, comps)
    local cfg = relationConfig(params, comps, quiet)

    local geo = Compose.Canon({ comps = comps, coll = plan and plan.comps })
    local relSig = Compose.Canon({ cfg = cfg, coll = plan and plan.cfg })
    local result = { omitted = omitted, sig = { geo = geo, rel = relSig } }
    local ran = { resolve = false, relate = false, style = true }

    local sameGeo = prev and prev.sig and prev.sig.geo == geo
    local cmodel
    if sameGeo then
        result.model = prev.model
        cmodel = prev.collective and prev.collective.model
    else
        result.model = Junction.Resolve(comps)
        if plan then cmodel = Junction.Resolve(plan.comps) end
        ran.resolve = true
    end
    if sameGeo and prev.sig.rel == relSig then
        result.related = prev.related
        result.collective = prev.collective and { id = prev.collective.id, model = cmodel,
                                                  related = prev.collective.related }
    else
        result.related = Junction.Relate(result.model, cfg)
        if plan then
            result.collective = { id = plan.id, model = cmodel, related = Junction.Relate(cmodel, plan.cfg) }
        end
        ran.relate = true
    end

    styleStage(result, params, art)
    return stats(result, ran)
end

-- Reruns only the style stage on prev's cached model: a new style, art or space.
-- params: { style, art, space }. Resolve and Relate are never called.
function Compose.Restyle(prev, params)
    local art = artParams(params)
    local result = { model = prev.model, related = prev.related, omitted = prev.omitted, sig = prev.sig }
    if prev.collective then
        result.collective = { id = prev.collective.id, model = prev.collective.model, related = prev.collective.related }
    end
    styleStage(result, params, art)
    return stats(result, { resolve = false, relate = false, style = true })
end
