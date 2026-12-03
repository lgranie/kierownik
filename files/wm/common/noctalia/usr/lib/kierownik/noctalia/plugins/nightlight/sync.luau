--!nonstrict
-- Night Light Sync service for Noctalia v5.5+.
-- While night light gamma is active: apply the configured night palette and
-- set a wallpaper from the configured night directory.
-- Otherwise: leave everything to the user's Noctalia settings, restoring the
-- day palette and wallpapers saved before the night switch. Wallpaper rotation
-- stays with Noctalia's own wallpaper automation.
-- Night state comes from the built-in nightlight watch callback (v5.5+), with
-- the config enabled/force flags checked first. Theme dark mode is deliberately
-- NOT used here: it tracks user theme preference, not the sun.
-- Settings live in plugin.toml (night_palette_source, night_palette,
-- night_wallpapers_dir).

local STATE_FILE = "night-sync.json"
local IMAGE_EXTS = { png = true, jpg = true, jpeg = true, webp = true, gif = true, svg = true, ico = true, jxl = true }

local state = { active = "day", day_scheme = nil, day_wallpapers = nil, day_wallpaper_dir = nil, index = 0, images_sig = "" }
local busy = true
local missing_logged = false
local fail_notified = false
local night_wallpaper_set = false
local dataDir = nil
local watch_id = nil

local function getDataPath()
    if not dataDir then
        local dir, err = noctalia.pluginDataDir()
        if not dir then
            noctalia.log("NightLight: pluginDataDir failed: " .. tostring(err))
            return nil
        end
        dataDir = dir
    end
    return dataDir .. "/" .. STATE_FILE
end

local function loadState()
    local path = getDataPath()
    if not path then return end
    local raw = noctalia.readFile(path)
    if not raw then return end
    local parsed = noctalia.json.decode(raw)
    if type(parsed) == "table" then
        if parsed.active == "night" then state.active = "night" end
        if type(parsed.day_scheme) == "table" then state.day_scheme = parsed.day_scheme end
        if type(parsed.day_wallpapers) == "table" then state.day_wallpapers = parsed.day_wallpapers end
        if type(parsed.index) == "number" then state.index = parsed.index end
        if type(parsed.images_sig) == "string" then state.images_sig = parsed.images_sig end
        if type(parsed.day_default) == "string" then state.day_default = parsed.day_default end
        if type(parsed.day_wallpaper_dir) == "string" then state.day_wallpaper_dir = parsed.day_wallpaper_dir end
    end
end

local function saveState()
    local path = getDataPath()
    if not path then return end
    local encoded = noctalia.json.encode(state)
    if encoded then noctalia.writeFile(path, encoded) end
end

local function setWallpaperDir(dir, cb)
    -- Wrap in double quotes for TOML config-set argument
    local escaped = string.gsub(dir, '"', '\\"')
    local ok = noctalia.runAsync({ "noctalia", "msg", "config-set", "wallpaper.directory", '"' .. escaped .. '"' }, function(result)
        local success = result.exitCode == 0
        if not success then
            noctalia.log("NightLight: failed to set wallpaper.directory: " .. tostring(result.stderr))
        end
        if cb then cb(success) end
    end)
    if not ok then
        noctalia.log("NightLight: failed to set wallpaper.directory: command not accepted")
        if cb then cb(false) end
    end
end

local function stripQuotes(value)
    -- Earlier versions saved config-get output, which is TOML text, so stored
    -- values carry literal quote layers.
    local out = noctalia.string.trim(value)
    while #out >= 2 do
        local first, last = string.sub(out, 1, 1), string.sub(out, -1)
        if (first == '"' and last == '"') or (first == "'" and last == "'") then
            out = noctalia.string.trim(string.sub(out, 2, -2))
        else
            break
        end
    end
    return out
end

local function fail(msg)
    noctalia.log("NightLight: " .. msg)
    if not fail_notified then
        fail_notified = true
        noctalia.notifyError("Night Light Sync", msg)
    end
end

local function nightConfig()
    return {
        source = noctalia.getConfig("night_palette_source") or "custom",
        name = noctalia.getConfig("night_palette") or "Ristretto",
        dir = noctalia.getConfig("night_wallpapers_dir") or "~/Pictures/Wallpapers-Night",
    }
end

local function nightState(nl)
    -- config flags take precedence
    if noctalia.getSetting("nightlight.force") == true then return true, "force" end
    if noctalia.getSetting("nightlight.enabled") ~= true then return false, "disabled" end
    -- watch state
    if nl and nl.active then return true, "watch" end
    return false, "day-default"
end

local function parseScheme(output)
    if type(output) ~= "string" then return nil end
    local source, name = string.match(output, "^(%S+)%s+(.-)%s*$")
    if not source or not name or name == "" then return nil end
    return { source = source, name = name }
end

local function getCurrentScheme(cb)
    local ok = noctalia.runAsync({ "noctalia", "msg", "color-scheme-get" }, function(result)
        if result.exitCode ~= 0 then
            cb(nil, "color-scheme-get failed: " .. tostring(result.stderr))
            return
        end
        local scheme = parseScheme(noctalia.string.trim(result.stdout or ""))
        if scheme then
            cb(scheme, nil)
        else
            cb(nil, "color-scheme-get gave unparsable output")
        end
    end)
    if not ok then cb(nil, "color-scheme-get not accepted") end
end

local function applyScheme(scheme, cb)
    local ok = noctalia.runAsync({ "noctalia", "msg", "color-scheme-set", scheme.source, scheme.name }, function(result)
        if cb then cb(result.exitCode == 0, tostring(result.stderr)) end
    end)
    if not ok and cb then cb(false, "color-scheme-set not accepted") end
end

local function saveDayWallpapers()
    local saved = {}
    local outputs = noctalia.outputs()
    if type(outputs) ~= "table" then return saved end
    for _, out in ipairs(outputs) do
        if type(out) == "table" and type(out.name) == "string" then
            saved[out.name] = noctalia.wallpaperPath(out.name)
        end
    end
    return saved
end

local function restoreDayWallpapers(cb)
    local commands = {}
    if type(state.day_default) == "string" and state.day_default ~= "" then
        table.insert(commands, { "noctalia", "msg", "wallpaper-set", state.day_default })
    end
    if type(state.day_wallpapers) == "table" then
        for connector, path in pairs(state.day_wallpapers) do
            if type(path) == "string" and path ~= "" and noctalia.fileExists(path) then
                table.insert(commands, { "noctalia", "msg", "wallpaper-set", connector, path })
            end
        end
    end
    local function run(index)
        if index > #commands then
            if cb then cb(true) end
            return
        end
        local ok = noctalia.runAsync(commands[index], function(result)
            if result.exitCode ~= 0 then
                noctalia.log("NightLight: failed to restore wallpaper: " .. tostring(result.stderr))
                if cb then cb(false) end
                return
            end
            run(index + 1)
        end)
        if not ok then
            noctalia.log("NightLight: failed to restore wallpaper: command not accepted")
            if cb then cb(false) end
        end
    end
    run(1)
end

local function normalizeDir(dir)
    local expanded = noctalia.expandPath(dir)
    return string.gsub(expanded, "/+$", "")
end

local function listImages(dir)
    local names = noctalia.listDir(dir)
    if not names then return nil end
    local images = {}
    for _, name in ipairs(names) do
        local ext = string.match(string.lower(name), "%.(%w+)$")
        if ext and IMAGE_EXTS[ext] then
            local info = noctalia.fileInfo(dir .. "/" .. name)
            if info and not info.isDir then table.insert(images, name) end
        end
    end
    table.sort(images)
    return images
end

local function setNightWallpaper(cfg)
    local dir = normalizeDir(cfg.dir)
    noctalia.mkdirAll(dir)
    local images = listImages(dir)
    if not images or #images == 0 then
        if not missing_logged then
            noctalia.log("NightLight: no wallpapers in " .. dir)
            missing_logged = true
        end
        return
    end
    missing_logged = false
    state.index = (state.index % #images) + 1
    noctalia.setWallpaper(dir .. "/" .. images[state.index])
    state.images_sig = table.concat(images, "\n")
    saveState()
end

local function nightDirImages(cfg)
    local dir = normalizeDir(cfg.dir)
    local images = listImages(dir) or {}
    return dir, images, table.concat(images, "\n")
end

local function underNightDir(cfg)
    local dir = normalizeDir(cfg.dir)
    local prefix = dir .. "/"
    local outputs = noctalia.outputs()
    if type(outputs) ~= "table" then return true end
    for _, out in ipairs(outputs) do
        if type(out) == "table" and type(out.name) == "string" then
            local path = noctalia.wallpaperPath(out.name)
            if type(path) ~= "string" or path == "" or string.sub(path, 1, #prefix) ~= prefix then
                return false
            end
        end
    end
    return true
end

local function ensureNightWallpaper(cfg, why)
    if not underNightDir(cfg) then
        noctalia.log("NightLight: applying night wallpaper (" .. why .. ")")
        setNightWallpaper(cfg)
    end
end

local healState

local function enterNight(cfg)
    missing_logged = false
    local night = { source = cfg.source, name = cfg.name }
    -- Snapshot everything day-related before any night mutation, otherwise a
    -- config reload can hand us night wallpapers as the day ones. Never record
    -- the night folder as the day value: a previous night must not become
    -- "day", or restoring would leave the wallpaper out of sync with the
    -- palette.
    local day_dir = noctalia.getSetting("wallpaper.directory")
    if type(day_dir) == "string" then
        state.day_wallpaper_dir = day_dir
        saveState()
    end
    getCurrentScheme(function(current, err)
        if not current then
            busy = false
            fail(err or "could not read current palette")
            return
        end
        local already = current.source == night.source and current.name == night.name
        if not already then
            state.day_scheme = current
            state.day_wallpapers = saveDayWallpapers()
            state.day_default = nil
            local def = noctalia.getSetting("wallpaper.default.path")
            if type(def) == "string" and def ~= "" then
                state.day_default = def
            end
        end
        healState()
        setWallpaperDir(normalizeDir(cfg.dir), function(dirOk)
            if dirOk == false then
                busy = false
                fail("wallpaper directory restore failed, keeping current palette")
                return
            end
            if not night_wallpaper_set then
                night_wallpaper_set = true
                setNightWallpaper(cfg)
            end
            if already then
                busy = false
                state.active = "night"
                saveState()
                fail_notified = false
            else
                applyScheme(night, function(ok, setErr)
                    busy = false
                    state.active = "night"
                    saveState()
                    if ok then
                        fail_notified = false
                    else
                        fail("night palette '" .. night.source .. " " .. night.name .. "' failed: " .. setErr)
                    end
                end)
            end
        end)
    end)
end

local function enterDay()
    missing_logged = false
    night_wallpaper_set = false
    local day = state.day_scheme
    -- Restore the wallpaper directory first, then reapply the saved wallpapers
    -- and palette, so wallpaper and palette end up back in sync.
    local function restoreWallpaperAndPalette(dirOk)
        if dirOk == false then
            busy = false
            fail("wallpaper directory restore failed, keeping current palette")
            return
        end
        restoreDayWallpapers(function(wallpaperOk)
            if not wallpaperOk then
                busy = false
                fail("wallpaper restore failed, keeping current palette")
                return
            end
            if type(day) ~= "table" then
                busy = false
                state.active = "day"
                saveState()
                fail("no saved day palette, keeping current")
                return
            end
            getCurrentScheme(function(current, err)
                if not current then
                    busy = false
                    fail(err or "could not read current palette")
                    return
                end
                if current.source ~= day.source or current.name ~= day.name then
                    applyScheme(day, function(ok, setErr)
                        busy = false
                        state.active = "day"
                        saveState()
                        if ok then
                            fail_notified = false
                        else
                            fail("day palette restore failed: " .. setErr)
                        end
                    end)
                else
                    busy = false
                    state.active = "day"
                    saveState()
                    fail_notified = false
                end
            end)
        end)
    end
    local dir = state.day_wallpaper_dir
    if type(dir) == "string" then
        local night_dir = normalizeDir(nightConfig().dir)
        if normalizeDir(dir) ~= night_dir then
            setWallpaperDir(dir, restoreWallpaperAndPalette)
            return
        end
    end
    restoreWallpaperAndPalette()
end

function healState()
    -- Drop values saved by the old config-get round trip and any "day" state
    -- that actually points into the night folder.
    local night_dir = normalizeDir(nightConfig().dir)
    local night_prefix = night_dir .. "/"
    local function underNightDir(path)
        return type(path) == "string" and string.sub(noctalia.expandPath(path), 1, #night_prefix) == night_prefix
    end
    if type(state.day_wallpaper_dir) == "string" then
        local dir = stripQuotes(state.day_wallpaper_dir)
        state.day_wallpaper_dir = (normalizeDir(dir) ~= night_dir) and dir or nil
    end
    if underNightDir(state.day_default) then state.day_default = nil end
    if type(state.day_wallpapers) == "table" then
        for connector, path in pairs(state.day_wallpapers) do
            if underNightDir(path) then state.day_wallpapers[connector] = nil end
        end
    end
    saveState()
end

local function onNightLightChange(nl)
    if busy then return end
    nl = nl or noctalia.nightlight.state()
    local cfg = nightConfig()
    local want, why = nightState(nl)
    if want then
        if state.active ~= "night" then
            busy = true
            noctalia.log("NightLight: night active (" .. why .. "), applying " .. cfg.source .. " " .. cfg.name)
            enterNight(cfg)
        else
            local _, _, sig = nightDirImages(cfg)
            if sig ~= "" and sig ~= state.images_sig then
                ensureNightWallpaper(cfg, "directory changed")
            end
        end
    elseif state.active ~= "day" then
        busy = true
        noctalia.log("NightLight: day active (" .. why .. "), restoring user settings")
        enterDay()
    end
end

function sync()
    onNightLightChange(nil)
end

local function reconcile()
    getCurrentScheme(function(current)
        if current and state.active == "night" then
            local cfg = nightConfig()
            local is_night = current.source == cfg.source and current.name == cfg.name
            local day = state.day_scheme
            local is_day = type(day) == "table" and current.source == day.source and current.name == day.name
            if not is_night and is_day then
                state.active = "day"
                saveState()
                noctalia.log("NightLight: stale night flag healed, will retry")
            end
        end
        busy = false
        if state.active == "night" then
            ensureNightWallpaper(nightConfig(), "startup check")
        end
        sync()
    end)
end

function update()
    sync()
end

function onConfigChanged()
    sync()
end

function onExit(_signal, reason)
    if (reason == "disable" or reason == "uninstall") and state.active == "night" then
        enterDay()
    end
    if watch_id then
        noctalia.nightlight.unwatch(watch_id)
        watch_id = nil
    end
end

noctalia.setUpdateInterval(5000)
loadState()
healState()

-- Register nightlight watch (v5.5+). The callback receives a table:
-- { enabled, force, active, transitioning, currentTemperature, targetTemperature,
--   dayTemperature, nightTemperature, calendarName }
watch_id = noctalia.nightlight.watch(onNightLightChange)

-- Initial reconcile in case state was already night before we started
reconcile()