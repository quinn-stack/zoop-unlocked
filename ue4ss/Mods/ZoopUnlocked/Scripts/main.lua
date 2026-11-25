-- Zoop Unlocked v2.3 for Lightyear Frontier (UE4SS Lua mod)
-- https://github.com/quinn-stack/zoop-unlocked
-- Copyright (C) 2026 Wade Quinn. Written with Claude (Anthropic). Licensed under GPL-3.0-or-later (see LICENSE).
--
-- 1. Turns on the game's own hidden "zoop" (hold place + drag = a line of pieces), which the developers shelved
--    behind the feature flag Features.Zoop. Only that flag is changed.
-- 2. Rectangles: drag diagonally. Floors fill sideways; walls stack upwards. Extra rows show live ghost previews.
-- 3. Extra rows follow the game's own rules: positions blocked by terrain, objects, built pieces or placed
--    blueprints are left out. In normal (non-free-build) mode everything is placed as blueprints, as usual.
-- Multiplayer: only the HOST needs the mod.

local MAX_TOTAL = 200
local MAX_ROWS = 20   -- same as the game's own line limit
local CC_PATH = "/Game/Blueprints/Constructs/BP_ConstructorComponent.BP_ConstructorComponent_C:"
local FLAG_PATH = "/Script/FarMechFeatureFlags.FeatureFlagManager:HasFeatureFlag"

local function log(s) print("[ZoopUnlocked] " .. s .. "\n") end
local function dot(a, b) return a.X * b.X + a.Y * b.Y end

_G.PB = _G.PB or { hooks = {}, pool = {}, key = nil }   -- _G explicitly, so a live reload finds it
local PB = _G.PB
PB.verbose = false   -- true = per-position blocked log
for path, ids in pairs(PB.hooks) do pcall(function() UnregisterHook(path, ids[1], ids[2]) end) end
PB.hooks = {}
local function hook(path, pre, post)
  local ok, a, b = pcall(function() return RegisterHook(path, pre, post or function() end) end)
  if ok then PB.hooks[path] = { a, b }; log("hooked " .. path) else log("FAILED to hook " .. path .. ": " .. tostring(a)) end
end

-- 1. feature flag -------------------------------------------------------------------------------------
local function isZoop(flag)
  local ok, r = pcall(function() return flag:get().TagName:ToString() end)
  return ok and r == "Features.Zoop"
end
if not _G.PB_SKIP_FLAG then   -- set only by a live reload, where the flag hook is already in place
  hook(FLAG_PATH, function(ctx, flag) if isZoop(flag) then return true end end,
                  function(ctx, flag) if isZoop(flag) then return true end end)
end

-- shared: which way is the piece flat, and how many extra rows does the crosshair ask for? ----------------
local function dot3(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local function axes(cc)
  local st = cc.ZoopStep
  return { cc.ZoopAxisX, cc.ZoopAxisY, cc.ZoopAxisZ }, { st.X, st.Y, st.Z }
end
-- thin side of the piece: 3 (Z) for floors, a horizontal axis for walls. Cached per piece type.
PB.thin = {}   -- re-measure pieces on every (re)load
local function thinIndex(cc)
  local name = "?"
  pcall(function() name = cc.EquippedConstructName:ToString() end)
  if PB.thin[name] then return PB.thin[name] end
  local idx = 3
  local ok, err = pcall(function()
    local h = cc.ActiveHologram
    if not h or not h:IsValid() then error("no hologram") end
    local org, ext = {}, {}
    h:GetActorBounds(true, org, ext, false)
    local A = axes(cc)
    local e = {}
    for i = 1, 3 do local a = A[i]; e[i] = math.abs(a.X) * ext.X + math.abs(a.Y) * ext.Y + math.abs(a.Z) * ext.Z end
    PB.ext = PB.ext or {}
    PB.ext[name] = { e[1], e[2], e[3] }   -- half-size of the piece along the zoop axes X, Y, Z
    local order = { 1, 2, 3 }; table.sort(order, function(x, y) return e[x] < e[y] end)
    if e[order[1]] < 0.6 * e[order[2]] then idx = order[1] end   -- clearly thin on one side; otherwise treat as a floor
    log(string.format("piece %s: sizes along axes %.0f / %.0f / %.0f -> %s", name, e[1], e[2], e[3], idx == 3 and "floor-like" or "wall-like"))
  end)
  if not ok then return 3 end   -- don't cache a failed guess
  PB.thin[name] = idx
  return idx
end
local function rowsFor(cc, lineCount)
  local A, S = axes(cc)
  local thin = thinIndex(cc)
  local D = cc.ZoopLineDirection
  local P, pstep, N, pi
  if thin == 3 then
    -- floors: the game's axes are untouched; rows go along whichever flat axis the line isn't on
    local li = (math.abs(dot3(D, A[2])) > math.abs(dot3(D, A[1]))) and 2 or 1
    pi = 3 - li
    P, pstep, N = A[pi], S[pi], A[3]
    PB.dbg = string.format("floor line=%d", li)
  else
    -- walls: our FindZoopLine hook overwrites the thin axis in the game's stored values, so rebuild the
    -- wall's own directions: along the wall (L), straight up (U), and its facing direction (N).
    local k = (thin == 1) and 2 or 1
    local L, sL = A[k], S[k]
    local U, sU = A[3], S[3]
    N = { X = L.Y, Y = -L.X, Z = 0 }
    if math.abs(dot3(D, U)) > math.abs(dot3(D, L)) then P, pstep, pi = L, sL, k else P, pstep, pi = U, sU, 3 end
    PB.dbg = string.format("wall line=%s", pi == 3 and "along" or "up")
  end
  local anchor = cc.ZoopAnchor
  local cam = FindFirstOf("BP_FarMechPlayerController_C").PlayerCameraManager
  local cl, cr = cam:GetCameraLocation(), cam:GetCameraRotation()
  local p, y = math.rad(cr.Pitch), math.rad(cr.Yaw)
  local f = { X = math.cos(p) * math.cos(y), Y = math.cos(p) * math.sin(y), Z = math.sin(p) }
  local denom = dot3(f, N)
  PB.dbg = PB.dbg .. string.format(" rowsAxis=%d step=%.0f denom=%.3f", pi, pstep, denom)
  if math.abs(denom) < 1e-3 then return 0, P, pstep, 1 end
  local t = dot3({ X = anchor.X - cl.X, Y = anchor.Y - cl.Y, Z = anchor.Z - cl.Z }, N) / denom
  if t <= 0 then return 0, P, pstep, 1 end
  local w = { X = cl.X + f.X * t - anchor.X, Y = cl.Y + f.Y * t - anchor.Y, Z = cl.Z + f.Z * t - anchor.Z }
  local side = dot3(w, P)
  PB.dbg = PB.dbg .. string.format(" t=%.0f side=%.0f", t, side)
  local rows = math.min(math.floor(math.abs(side) / pstep + 0.5), MAX_ROWS)
  local perRow = lineCount + 1
  if rows * perRow + lineCount > MAX_TOTAL then rows = math.floor((MAX_TOTAL - lineCount) / perRow) end
  return math.max(rows, 0), P, pstep, (side < 0 and -1 or 1)
end

-- the game's own line: never along the piece's thin side (walls went up/through instead of along) --------
local FIND_PATH = "/Script/FarMech.SnappingFunctionLibrary:FindZoopLine"
hook(FIND_PATH, function(ctx, anchorP, axP, ayP, azP, stepP)
  local ok, err = pcall(function()
    local cc = FindFirstOf("BP_ConstructorComponent_C")
    if not cc or not cc:IsValid() then return end
    local thin = thinIndex(cc)
    if thin == 3 then return end   -- floors: leave the game's own line logic exactly as it is
    local ps = { axP, ayP, azP }
    local keep = (thin == 3) and 1 or (thin == 1 and 2 or 1)   -- an in-plane axis to copy over the thin one
    if thin == 3 then keep = 1 end
    local src, dst = ps[keep]:get(), ps[thin]:get()
    dst.X, dst.Y, dst.Z = src.X, src.Y, src.Z
    local st = stepP:get()
    local sv = { st.X, st.Y, st.Z }
    sv[thin] = sv[keep]
    st.X, st.Y, st.Z = sv[1], sv[2], sv[3]
  end)
  if not ok and PB.debug then log("FindZoopLine hook error: " .. tostring(err)) end
end)

-- 3. preview pool ---------------------------------------------------------------------------------------
local GS = nil
-- add an actor to a ghost's IgnoredActors list (the game's own ghosts ignore the player, the mech, the
-- starting piece etc.; ours start with an empty list and so collide with those)
local function addIgnored(g, o)
  if not g or not o then return end
  pcall(function()
    if not o:IsValid() then return end
    local arr = g.IgnoredActors
    local n = arr:GetArrayNum()
    for i = 1, n do local x = arr[i]; if x and x:IsValid() and x:GetAddress() == o:GetAddress() then return end end
    arr[n + 1] = o
  end)
end
local function copyIgnored(g, template)
  pcall(function()
    local src = template.IgnoredActors
    for i = 1, src:GetArrayNum() do addIgnored(g, src[i]) end
  end)
end
-- Ghost set-up after spawning. Kept in PB so it can be swapped live while testing.
PB.afterSpawn = PB.afterSpawn or function(a, template)
  a["Set Material Color"](a, true)
  a:SetActorEnableCollision(false)   -- otherwise the game's own zoop counts our ghosts as obstacles
end
local function clearPool(why)
  if PB.debug and #PB.pool > 0 then log("clear " .. #PB.pool .. " ghosts: " .. tostring(why)) end
  for _, a in ipairs(PB.pool) do pcall(function() if a:IsValid() then a:K2_DestroyActor() end end) end
  PB.pool = {}; PB.key = nil
end
local function spawnLike(template, loc, rot)
  GS = GS or StaticFindObject("/Script/Engine.Default__GameplayStatics")
  local yaw = math.rad(rot.Yaw) / 2
  local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(yaw), W = math.cos(yaw) },
               Translation = { X = loc.X, Y = loc.Y, Z = loc.Z }, Scale3D = { X = 1, Y = 1, Z = 1 } }
  local a = GS:BeginDeferredActorSpawnFromClass(template, template:GetClass(), xf, 1, nil)
  if not a or not a:IsValid() then return nil end
  -- tell the ghost which piece it is before it finishes spawning (this is what builds its mesh)
  a.BuildingClass = template.BuildingClass
  a.ConstructName = template.ConstructName
  a = GS:FinishSpawningActor(a, xf)
  if a and a:IsValid() then
    a:K2_SetActorLocationAndRotation({ X = loc.X, Y = loc.Y, Z = loc.Z }, { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll }, false, {}, true)
    copyIgnored(a, template)
    local ok, e = pcall(PB.afterSpawn, a, template)
    if not ok and PB.debug then log("afterSpawn error: " .. tostring(e)) end
  end
  return a
end
local function updatePreview(cc)
  local previews = cc.ZoopPreviews
  local n = previews:GetArrayNum()
  local anchorH = cc.ZoopAnchorHologram
  if n < 1 or not anchorH or not anchorH:IsValid() then clearPool("no line previews (" .. n .. ")"); return end
  local rows, P, pstep, sign = rowsFor(cc, n)
  local first = previews[1]:K2_GetActorLocation()
  local key = string.format("%d/%d/%d/%.0f/%.0f", n, rows, sign, first.X, first.Y)
  if key == PB.key then return end
  PB.key = key
  if PB.debug then log("preview: line " .. n .. ", rows " .. rows .. ", pool " .. #PB.pool) end
  -- base row = start point + current line previews (positions; the anchor hologram itself sits at the origin)
  local za, zr = cc.ZoopAnchor, cc.ZoopRotation
  local base = { { loc = { X = za.X, Y = za.Y, Z = za.Z }, rot = { Pitch = zr.Pitch, Yaw = zr.Yaw, Roll = zr.Roll }, src = previews[1] } }
  for i = 1, n do
    local pv = previews[i]
    local l, r = pv:K2_GetActorLocation(), pv:K2_GetActorRotation()
    table.insert(base, { loc = { X = l.X, Y = l.Y, Z = l.Z }, rot = { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll }, src = pv })
  end
  local need = rows * #base
  while #PB.pool > need do local a = table.remove(PB.pool); pcall(function() a:K2_DestroyActor() end) end
  local idx = 0
  for r = 1, rows do
    local ox, oy, oz = P.X * pstep * r * sign, P.Y * pstep * r * sign, P.Z * pstep * r * sign
    for _, b in ipairs(base) do
      idx = idx + 1
      local src, l, rot = b.src, b.loc, b.rot
      local loc = { X = l.X + ox, Y = l.Y + oy, Z = l.Z + oz }
      local a = PB.pool[idx]
      if a and a:IsValid() then
        a:K2_SetActorLocationAndRotation(loc, { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll }, false, {}, true)
      else
        local ok, na = pcall(spawnLike, src, loc, rot)
        if ok and na then
          PB.pool[idx] = na
          if PB.debug and idx <= 2 then local l2 = na:K2_GetActorLocation(); log(string.format("spawned %s at %.0f %.0f %.0f hidden=%s", na:GetFullName(), l2.X, l2.Y, l2.Z, tostring(na.bHidden))) end
        else log("preview spawn failed: " .. tostring(na)); return end
      end
    end
  end
end
-- Is one of our ghosts blocked? Asks the game's own zoop check, and the hologram's own collision check.
local function ghostBlocked(cc, g)
  if not g or not g:IsValid() then return false, "no ghost" end
  local r1, r2 = nil, nil
  local ok1, e1 = true, nil   -- cc:IsZoopSlotBlocked can't be called from Lua here (out-parameter error), so skip it
  addIgnored(g, PB.anchorObj)
  pcall(function() addIgnored(g, cc.ZoopHiddenHologram) end)
  pcall(function() addIgnored(g, cc.ZoopAnchorHologram) end)
  pcall(function() addIgnored(g, cc.ActiveHologram) end)
  pcall(function() local pv = cc.ZoopPreviews; for i = 1, pv:GetArrayNum() do addIgnored(g, pv[i]) end end)
  local ok2, e2 = pcall(function() local t = {}; local r = g:IsBlockedByCollisions(t); r2 = r; if type(r) ~= "boolean" then for _, v in pairs(t) do if type(v) == "boolean" then r2 = v end end end end)
  -- the game's zoop overlap check, done the way the game does it: things this position OVERLAPS, minus things it
  -- merely TOUCHES (neighbours), and never the piece the zoop started from
  local r3, names = false, {}
  local ok3, e3 = pcall(function()
    local lib = StaticFindObject("/Script/FarMech.Default__SnappingFunctionLibrary")
    local function toList(arr)
      local list = {}
      if type(arr) == "table" then for _, x in ipairs(arr) do list[#list + 1] = x end
      elseif arr ~= nil then
        local okA = pcall(function() arr:ForEach(function(i, e) list[#list + 1] = e:get() end) end)
        if not okA then pcall(function() for i = 1, arr:GetArrayNum() do list[#list + 1] = arr[i] end end) end
      end
      for i, o in ipairs(list) do
        local okg, inner = pcall(function() return o:get() end)   -- entries may be wrapped references
        if okg and inner ~= nil then list[i] = inner end
      end
      return list
    end
    pcall(function() g:SetActorEnableCollision(true) end)   -- our ghosts have collision off; the queries need it on
    local overlaps = toList(lib:FindZoopSlotOverlaps(g, {}))
    local neighbours = {}
    pcall(function() neighbours = toList(lib:FindZoopSlotNeighbours(g, {})) end)
    pcall(function() g:SetActorEnableCollision(false) end)
    local function same(a, b) local ok, r = pcall(function() return a:GetAddress() == b:GetAddress() end); if ok then return r end; return a == b end
    local function isIn(o, list) for _, x in ipairs(list) do if same(o, x) then return true end end; return false end
    if PB.verbose then names[#names + 1] = "raw=" .. #overlaps .. " nb=" .. #neighbours end
    for _, o in ipairs(overlaps) do
      local valid = false
      pcall(function() valid = o:IsValid() end)
      if valid then
        local nm = o:GetFullName()
        local ignore = same(o, g) or isIn(o, neighbours) or (PB.anchorObj ~= nil and same(o, PB.anchorObj))
        for _, pg in ipairs(PB.pool) do if same(pg, o) then ignore = true end end
        -- ghosts that aren't placed (ours, the game's line previews, the cursor hologram) don't count;
        -- placed blueprints DO count
        if not ignore and nm:find("Hologram", 1, true) then
          local placed = false
          pcall(function() placed = o:IsPlacedNative() end)
          if not placed then ignore = true end
        end
        if not ignore and not nm:find("VIRTUAL_", 1, true) then
          r3 = true
          if #names < 4 then names[#names + 1] = (nm:match("([%w_]+)_C_%d+$") or nm:match("[^%.]+$")) end
        end
      end
    end
  end)
  if PB.verbose and not ok3 then log("FindZoopSlotOverlaps error: " .. tostring(e3):sub(1, 160)) end
  local info = string.format("collisions=%s%s overlaps=%s%s %s", tostring(r2), ok2 and "" or "(err)", tostring(r3), ok3 and "" or "(err)", table.concat(names, ","))
  if PB.verbose and not ok1 then log("IsZoopSlotBlocked error: " .. tostring(e1):sub(1, 160)) end
  if PB.verbose and not ok2 then log("IsBlockedByCollisions error: " .. tostring(e2):sub(1, 160)) end
  return (r2 == true) or (r3 == true), info
end

-- The build component is a Blueprint that loads with the world, not at game start, so attach once it exists.
local function installBuildHooks()
  hook(CC_PATH .. "TickZoop", function(ctx)
    local ok, err = pcall(function()
      local cc = ctx:get()
      if cc.ZoopAnchored then updatePreview(cc) elseif #PB.pool > 0 then clearPool("not anchored") end
    end)
    if not ok then log("preview error: " .. tostring(err)); clearPool("error") end
  end)
  hook(CC_PATH .. "ResetZoop", function() pcall(clearPool, "ResetZoop") end)

  -- 2. rectangle on release ------------------------------------------------------------------------------
  hook(CC_PATH .. "Server_ZoopLine", function(ctx, slotsP, rotP, anchorP)
    local ok, err = pcall(function()
      local cc = ctx:get()
      PB.anchorObj = nil
      pcall(function() local a0 = anchorP:get(); if a0 and a0:IsValid() then PB.anchorObj = a0 end end)
      local slots = slotsP:get()
      local n = slots:GetArrayNum()
      local rows, P, pstep, sign = rowsFor(cc, n)
      log(string.format("line of %d, %d extra rows [%s]", n, rows, tostring(PB.dbg)))
      if rows < 1 then clearPool("built"); return end
      local a = cc.ZoopAnchor
      local base = { { X = a.X, Y = a.Y, Z = a.Z } }
      for i = 1, n do local s = slots[i]; table.insert(base, { X = s.X, Y = s.Y, Z = s.Z }) end
      -- find the ghost sitting at each position (by distance, so a different count can't put us out of step)
      local ghostAt = {}
      for _, g in ipairs(PB.pool) do
        pcall(function() local l = g:K2_GetActorLocation(); table.insert(ghostAt, { g = g, X = l.X, Y = l.Y, Z = l.Z }) end)
      end
      local function nearest(x, y, z)
        local best, bd = nil, 60 * 60
        for _, e in ipairs(ghostAt) do
          local d = (e.X - x) ^ 2 + (e.Y - y) ^ 2 + (e.Z - z) ^ 2
          if d < bd then best, bd = e.g, d end
        end
        return best
      end
      local idx, skipped, noGhost, shown = n, 0, 0, 0
      for r = 1, rows do
        local ox, oy, oz = P.X * pstep * r * sign, P.Y * pstep * r * sign, P.Z * pstep * r * sign
        for _, s in ipairs(base) do
          local x, y, z = s.X + ox, s.Y + oy, s.Z + oz
          local g = nearest(x, y, z)
          local blocked, info = false, "no ghost here"
          if g then blocked, info = ghostBlocked(cc, g)
          else
            noGhost = noGhost + 1
            local tmpl = cc.ActiveHologram
            local rot = cc.ZoopRotation
            local ok3, tg = pcall(spawnLike, tmpl, { X = x, Y = y, Z = z }, { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll })
            if ok3 and tg and tg:IsValid() then
              blocked, info = ghostBlocked(cc, tg)
              info = "temp ghost: " .. info
              pcall(function() tg:K2_DestroyActor() end)
            else info = "temp ghost failed: " .. tostring(tg) end
          end
          if PB.verbose and shown < 40 then shown = shown + 1; log(string.format("  slot %.0f %.0f: %s -> %s", x, y, info, blocked and "SKIP" or "build")) end
          if blocked and not PB.verbose and skipped < 3 then log(string.format("  left out %.0f %.0f: %s", x, y, info)) end
          if blocked then skipped = skipped + 1
          else idx = idx + 1; slots[idx] = { X = x, Y = y, Z = z } end
        end
      end
      if noGhost > 0 then log(noGhost .. " positions had no ghost, checked with a temporary one") end
      log("sending " .. slots:GetArrayNum() .. " slots (" .. skipped .. " blocked ones left out)")
      clearPool("built")
    end)
    if not ok then log("ERROR " .. tostring(err)); pcall(clearPool, "error") end
  end)
end
PB.installed = false
LoopAsync(2000, function()
  if PB.installed then return true end
  local fn = StaticFindObject(CC_PATH .. "Server_ZoopLine")
  if fn and fn:IsValid() then
    PB.installed = true
    ExecuteInGameThread(function() installBuildHooks(); log("build hooks attached") end)
    return true
  end
  return false
end)

-- Live reload for development: drop a file called reload.now in this mod's folder and the mod re-runs itself
-- (its old hooks are removed first, via PB.hooks above).
local SELF = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/")
local MODDIR = SELF:match("^(.*)/Scripts/[^/]*$")
if MODDIR and not _G.PB_RELOAD_LOOP then
  _G.PB_RELOAD_LOOP = true
  LoopAsync(2000, function()
    local f = io.open(MODDIR .. "/reload.now", "r")
    if f then
      f:close(); os.remove(MODDIR .. "/reload.now")
      ExecuteInGameThread(function()
        local ok, err = pcall(dofile, SELF)
        log(ok and "reloaded" or ("RELOAD FAILED: " .. tostring(err)))
      end)
    end
    return false
  end)
end

log("loaded")
