-- Bluetooth auto-switch script
-- Automatically switches to bluetooth headset/speaker on connect
-- Restores previous device on disconnect

local log = Log.open_topic("bluetooth-auto-switch")

local function get_default_sink()
    local om = ObjectManager {
        Interest {
            type = "node",
            Constraint { "media.class", "equals", "Audio/Sink" },
            Constraint { "node.name", "matches", "auto_default_*" }
        }
    }
    om:activate()
    local sink = om:lookup({ Constraint { "node.name", "equals", "auto_default_sink" } })
    om:deactivate()
    return sink
end

local function get_default_source()
    local om = ObjectManager {
        Interest {
            type = "node",
            Constraint { "media.class", "equals", "Audio/Source" },
            Constraint { "node.name", "matches", "auto_default_*" }
        }
    }
    om:activate()
    local source = om:lookup({ Constraint { "node.name", "equals", "auto_default_source" } })
    om:deactivate()
    return source
end

local function find_bluetooth_a2dp_sink()
    local om = ObjectManager {
        Interest {
            type = "node",
            Constraint { "media.class", "equals", "Audio/Sink" },
            Constraint { "device.api", "equals", "bluez" },
            Constraint { "node.name", "matches", "*a2dp*" }
        }
    }
    om:activate()
    local sink = om:iterate()()
    om:deactivate()
    return sink
end

local function find_bluetooth_headset_sink()
    local om = ObjectManager {
        Interest {
            type = "node",
            Constraint { "media.class", "equals", "Audio/Sink" },
            Constraint { "device.api", "equals", "bluez" },
            Constraint { "node.name", "matches", "*headset*" }
        }
    }
    om:activate()
    local sink = om:iterate()()
    om:deactivate()
    return sink
end

local function find_bluetooth_source()
    local om = ObjectManager {
        Interest {
            type = "node",
            Constraint { "media.class", "equals", "Audio/Source" },
            Constraint { "device.api", "equals", "bluez" }
        }
    }
    om:activate()
    local source = om:iterate()()
    om:deactivate()
    return source
end

-- Store previous default devices
local prev_sink = nil
local prev_source = nil

-- Monitor bluetooth device connections
local device_om = ObjectManager {
    Interest {
        type = "device",
        Constraint { "device.api", "equals", "bluez" }
    }
}

device_om:connect("object-added", function(om, device)
    local props = device.properties
    local name = props["device.name"] or "unknown"
    log:info("Bluetooth device added: " .. name)

    -- Find A2DP sink for this device
    local sink = find_bluetooth_a2dp_sink()
    if sink then
        log:info("Switching to Bluetooth A2DP sink: " .. sink.properties["node.name"])
        prev_sink = get_default_sink()
        prev_source = get_default_source()

        -- Set as default
        sink:request_session_proxy():set_default_node("Audio/Sink", sink.properties["object.id"])
    end

    -- Find source for this device
    local source = find_bluetooth_source()
    if source then
        log:info("Switching to Bluetooth source: " .. source.properties["node.name"])
        source:request_session_proxy():set_default_node("Audio/Source", source.properties["object.id"])
    end
end)

device_om:connect("object-removed", function(om, device)
    local props = device.properties
    local name = props["device.name"] or "unknown"
    log:info("Bluetooth device removed: " .. name)

    -- Restore previous sink
    if prev_sink then
        log:info("Restoring previous sink: " .. prev_sink.properties["node.name"])
        prev_sink:request_session_proxy():set_default_node("Audio/Sink", prev_sink.properties["object.id"])
        prev_sink = nil
    end

    -- Restore previous source
    if prev_source then
        log:info("Restoring previous source: " .. prev_source.properties["node.name"])
        prev_source:request_session_proxy():set_default_node("Audio/Source", prev_source.properties["object.id"])
        prev_source = nil
    end
end)

device_om:activate()