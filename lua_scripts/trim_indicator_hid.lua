local ffi = require("ffi")

-- =============================================================================
-- 1. USB HID TRIM SERVO SETTINGS (Raw HID Usage Page 0xFFC0, 64-Byte Report)
-- =============================================================================
local HID_VID               = 0x2341 -- Vendor ID (hex)
local HID_PID               = 0x8032 -- Product ID (hex)
local HID_USAGE_PAGE        = 0xFFC0 -- Raw HID Usage Page
local HID_REPORT_ID         = 0x00   -- Windows HIDAPI Report ID prefix (stripped by driver)
local SET_INDICATOR_COMMAND = 0x01   -- Byte 0 command header
local INVERT_TRIM           = false  -- Set true if the indicator moves backward
local SEND_EPSILON          = 0.002  -- Minimum float change required to send a USB packet

-- =============================================================================
-- 2. DATAREFS & STATE VARIABLES
-- =============================================================================
dataref("flight_time", "sim/time/total_flight_time_sec", "readonly")
-- Elevator trim: -1.0 (full nose down) to 0.0 (takeoff/neutral) to +1.0 (full nose up)
dataref("elev_trim",   "sim/cockpit2/controls/elevator_trim", "readonly")

local hid_dev = nil
local last_sent_trim = nil
local reconnect_timer = 0
local health_check_timer = 0
local last_flight_time = 0

-- Reusable FFI union to extract 4 little-endian IEEE 754 float bytes
local float_buf = ffi.new("float[1]")
local byte_view = ffi.cast("uint8_t*", float_buf)

-- =============================================================================
-- 3. HID DISCONNECT, CONNECTION & SEND HELPERS
-- =============================================================================
local function disconnect_trim_hid(reason)
    if hid_dev ~= nil then
        logMsg("Trim Indicator Script: Disconnected (" .. tostring(reason) .. "). Waiting to reconnect...")
        pcall(hid_close, hid_dev)
        hid_dev = nil
    end
    last_sent_trim = nil
    reconnect_timer = 0
    health_check_timer = 0
end

local function connect_trim_hid(refresh_table)
    if hid_dev ~= nil then
        pcall(hid_close, hid_dev)
        hid_dev = nil
    end

    -- Refresh FlyWithLua's internal ALL_HID_DEVICES table when scanning for a reconnected device
    if refresh_table and type(create_HID_table) == "function" then
        pcall(create_HID_table)
    end

    if ALL_HID_DEVICES == nil then return false end

    for i, dev in ipairs(ALL_HID_DEVICES) do
        if dev.vendor_id == HID_VID and dev.product_id == HID_PID and dev.usage_page == HID_USAGE_PAGE then
            local ok, handle = pcall(hid_open_path, dev.path)
            if ok and handle ~= nil then
                hid_dev = handle
                pcall(hid_set_nonblocking, hid_dev, 1)
                last_sent_trim = nil -- Force immediate position update on reconnect
                health_check_timer = 0
                logMsg("Trim Indicator Script: Connected Raw HID 0xFFC0 at " .. tostring(dev.path))
                return true
            end
        end
    end
    return false
end

local function is_hid_alive()
    if hid_dev == nil then return false end
    -- Non-blocking read returns nil/0 if connected with no data, or -1 / error if unplugged
    local ok, res = pcall(hid_read, hid_dev, 1)
    if not ok or res == -1 then
        disconnect_trim_hid("USB device removed")
        return false
    end
    return true
end

local function send_trim_hid(trim_val)
    if hid_dev == nil then return false end

    -- Convert float (-1.0 to 1.0) into 4 little-endian bytes
    float_buf[0] = trim_val
    local b0 = byte_view[0]
    local b1 = byte_view[1]
    local b2 = byte_view[2]
    local b3 = byte_view[3]

    -- [1] = Report ID (0x00), [2] = Byte 0 (SET_INDICATOR_COMMAND), [3..6] = Bytes 1..4 (LE float), [7..65] = 0x00 padding
    local packet = { HID_REPORT_ID, SET_INDICATOR_COMMAND, b0, b1, b2, b3 }
    for i = 7, 65 do
        packet[i] = 0x00
    end

    local ok, bytes_written = pcall(hid_write, hid_dev, unpack(packet))
    if not ok or bytes_written == nil or bytes_written < 0 then
        disconnect_trim_hid("write failed")
        return false
    end
    return true
end

-- Initial connection attempt on script load
if not connect_trim_hid(false) then
    logMsg("Trim Indicator Script: Raw HID 0x2341:0x8032 not found on load. Will auto-connect when plugged in.")
end

-- =============================================================================
-- 4. CONTINUOUS UPDATE LOOP (HOT-PLUG HID TRIM FLOAT)
-- =============================================================================
function update_trim_indicator()
    -- Force resend on flight reset or airport reposition
    if flight_time < last_flight_time or (flight_time < 1.0 and last_flight_time > 2.0) then
        last_sent_trim = nil
    end
    last_flight_time = flight_time

    -- 1. If disconnected, poll once every ~120 frames (~2 seconds) to avoid frame stutters
    if hid_dev == nil then
        reconnect_timer = reconnect_timer + 1
        if reconnect_timer >= 120 then
            reconnect_timer = 0
            connect_trim_hid(true)
        end
        return
    end

    -- 2. Periodic health check (~once per second) to catch unplugs even when trim is idle
    health_check_timer = health_check_timer + 1
    if health_check_timer >= 60 then
        health_check_timer = 0
        if not is_hid_alive() then
            return
        end
    end

    -- 3. Clamp elevator_trim strictly to [-1.0, 1.0]
    local val = elev_trim
    if val < -1.0 then val = -1.0 end
    if val >  1.0 then val =  1.0 end
    if INVERT_TRIM then val = -val end

    -- 4. Send when forced (nil / reconnect) or when change exceeds SEND_EPSILON
    if last_sent_trim == nil or math.abs(val - last_sent_trim) >= SEND_EPSILON or (val == 0.0 and last_sent_trim ~= 0.0) then
        if send_trim_hid(val) then
            last_sent_trim = val
            health_check_timer = 0
        end
    end
end

do_every_frame("update_trim_indicator()")

-- Close the HID handle cleanly when scripts reload or X-Plane exits
do_on_exit("if hid_dev ~= nil then pcall(hid_close, hid_dev) hid_dev = nil end")
