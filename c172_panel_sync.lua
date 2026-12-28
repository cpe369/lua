local is_c172 = (PLANE_ICAO == "C172") or (AIRCRAFT_FILENAME ~= nil and AIRCRAFT_FILENAME:find("Cessna_172", 1, true) ~= nil)

if is_c172 then
    -- =========================================================================
    -- 1. USB HID FLAP SERVO SETTINGS (Raw HID Usage Page 0xFFC0, 64-Byte Report)
    -- =========================================================================
    local HID_VID               = 0x2341 -- Vendor ID (hex)
    local HID_PID               = 0x8033 -- Product ID (hex)
    local HID_USAGE_PAGE        = 0xFFC0 -- Raw HID Usage Page
    local HID_REPORT_ID         = 0x00   -- Windows HIDAPI Report ID prefix (stripped by driver)
    local SET_INDICATOR_COMMAND = 0x01   -- Byte 0 command header
    local SERVO_MIN             = 0      -- Value sent at 0% flaps
    local SERVO_MAX             = 100    -- Value sent at 100% flaps (0 to 100)
    local INVERT_SERVO          = false  -- Set true if the needle sweeps backward

    -- =========================================================================
    -- 2. JOYSTICK MENU AXIS ENUM ASSIGNMENTS
    --    Assign your 6 pots to these functions in X-Plane's Settings > Joystick
    -- =========================================================================
    local ENUM_RADIO_LIGHT  = 57 -- Cowl flaps 1
    local ENUM_PANEL_LIGHT  = 58 -- Cowl flaps 2
    local ENUM_PEDESTAL_LT  = 59 -- Cowl flaps 3
    local ENUM_GLARESHIELD  = 60 -- Cowl flaps 4
    local ENUM_PILOT_DOME   = 61 -- Cowl flaps 5
    local ENUM_COPILOT_DOME = 62 -- Cowl flaps 6

    -- =========================================================================
    -- 3. DATAREFS & STATE VARIABLES
    -- =========================================================================
    dataref("flight_time", "sim/time/total_flight_time_sec", "readonly")
    dataref("flap_ratio",  "sim/cockpit2/controls/flap_system_deploy_ratio", "readonly")

    local mapped_axes   = dataref_table("sim/joystick/joy_mapped_axis_value")
    local assigned_axes = dataref_table("sim/joystick/joystick_axis_assignments")

    dataref("cabin_heat",      "sim/cockpit2/switches/custom_slider_on", "readonly", 12)
    dataref("cabin_air",       "sim/cockpit2/switches/custom_slider_on", "readonly", 13)
    dataref("alt_static_air",  "sim/cockpit2/switches/alternate_static_air_ratio", "writable")
    dataref("carb_heat",       "sim/cockpit2/engine/actuators/carb_heat_ratio", "writable", 0)

    dataref("radio_lt",        "sim/cockpit2/switches/instrument_brightness_ratio", "writable", 0)
    dataref("panel_lt",        "sim/cockpit2/switches/instrument_brightness_ratio", "writable", 1)
    dataref("pedestal_lt",     "sim/cockpit2/switches/instrument_brightness_ratio", "writable", 2)

    dataref("glareshield_lt",  "sim/cockpit2/switches/panel_brightness_ratio", "writable", 3)
    dataref("pilot_dome_lt",   "sim/cockpit2/switches/panel_brightness_ratio", "writable", 0)
    dataref("copilot_dome_lt", "sim/cockpit2/switches/panel_brightness_ratio", "writable", 1)

    local hid_dev = nil
    local last_servo_byte = -1
    local reconnect_timer = 0
    local last_flight_time = 0
    local synced = false
    local frame_delay = 0

    -- =========================================================================
    -- 4. SWITCH COMMAND FUNCTIONS (CABIN HEAT/AIR, ALT STATIC, CARB HEAT)
    -- =========================================================================
    function c172_cabin_heat_on()
        if cabin_heat == 0 then command_once("sim/operation/slider_13") end
    end

    function c172_cabin_heat_off()
        if cabin_heat == 1 then command_once("sim/operation/slider_13") end
    end

    function c172_cabin_air_on()
        if cabin_air == 0 then command_once("sim/operation/slider_14") end
    end

    function c172_cabin_air_off()
        if cabin_air == 1 then command_once("sim/operation/slider_14") end
    end

    function c172_alt_static_air_on()
        alt_static_air = 1.0
    end

    function c172_alt_static_air_off()
        alt_static_air = 0.0
    end

    function c172_carb_heat_on()
        carb_heat = 1.0
    end

    function c172_carb_heat_off()
        carb_heat = 0.0
    end

    -- =========================================================================
    -- 5. AUTO-DETECT UI BUTTON ASSIGNMENTS FROM X-PLANE JOYSTICK PREFS
    -- =========================================================================
    local function find_bound_buttons(cmd_string)
        local found = {}
        local seen = {}
        local files = { SYSTEM_DIRECTORY .. "Output/preferences/X-Plane Joystick Settings.prf" }

        local profile_dir = SYSTEM_DIRECTORY .. "Output/preferences/control profiles/"
        local dir_list = directory_to_table(profile_dir)
        if dir_list ~= nil then
            for _, fname in ipairs(dir_list) do
                if fname:match("%.prf$") then
                    table.insert(files, profile_dir .. fname)
                end
            end
        end

        for _, filepath in ipairs(files) do
            local f = io.open(filepath, "r")
            if f ~= nil then
                for line in f:lines() do
                    local btn_str, assigned_cmd = line:match("^_joy_BUTN_use(%d+)%s+(.+)$")
                    if btn_str ~= nil and assigned_cmd ~= nil then
                        assigned_cmd = assigned_cmd:gsub("%s+$", "")
                        local btn_id = tonumber(btn_str)
                        if assigned_cmd == cmd_string and btn_id ~= nil and not seen[btn_id] then
                            seen[btn_id] = true
                            table.insert(found, btn_id)
                        end
                    end
                end
                f:close()
            end
        end
        return found
    end

    local function sync_command_switches(on_cmd, off_fn, on_fn)
        local btn_ids = find_bound_buttons(on_cmd)
        if #btn_ids == 0 then return end

        local any_pressed = false
        for _, id in ipairs(btn_ids) do
            if button(id) then
                any_pressed = true
                break
            end
        end

        if any_pressed then
            on_fn()
        else
            off_fn()
        end
    end

    -- =========================================================================
    -- 6. HID CONNECTION, RECONNECTION & SEND HELPERS
    -- =========================================================================
    local function connect_flap_hid(refresh_table)
        if hid_dev ~= nil then
            pcall(hid_close, hid_dev)
            hid_dev = nil
        end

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
                    last_servo_byte = -1
                    logMsg("C172 Panel Script: Connected Raw HID 0xFFC0 at " .. tostring(dev.path))
                    return true
                end
            end
        end
        return false
    end

    local function send_flap_hid(servo_val)
        if hid_dev == nil then return false end

        -- [1] = Report ID (0x00), [2] = Byte 0 (SET_INDICATOR_COMMAND), [3] = Byte 1 (Servo 0-100), [4..65] = 0x00 padding
        local packet = { HID_REPORT_ID, SET_INDICATOR_COMMAND, servo_val }
        for i = 4, 65 do
            packet[i] = 0x00
        end

        local ok, bytes_written = pcall(hid_write, hid_dev, unpack(packet))
        if not ok or bytes_written == nil or bytes_written < 0 then
            logMsg("C172 Panel Script: Raw HID disconnected (write failed). Waiting to reconnect...")
            pcall(hid_close, hid_dev)
            hid_dev = nil
            last_servo_byte = -1
            return false
        end
        return true
    end

    if not connect_flap_hid(false) then
        logMsg("C172 Panel Script: Raw HID 0x2341:0x8033 not found on load. Will auto-connect when plugged in.")
    end

    -- =========================================================================
    -- 7. AXIS HELPERS
    -- =========================================================================
    local function is_enum_assigned(enum_id)
        for i = 0, 499 do
            if assigned_axes[i] == enum_id then
                return true
            end
        end
        return false
    end

    local function read_mapped_pot(enum_id)
        local val = mapped_axes[enum_id]
        if val < 0.02 then return 0.0 end
        if val > 0.98 then return 1.0 end
        return val
    end

    local has_radio = is_enum_assigned(ENUM_RADIO_LIGHT)
    local has_panel = is_enum_assigned(ENUM_PANEL_LIGHT)
    local has_ped   = is_enum_assigned(ENUM_PEDESTAL_LT)
    local has_glare = is_enum_assigned(ENUM_GLARESHIELD)
    local has_pdome = is_enum_assigned(ENUM_PILOT_DOME)
    local has_cdome = is_enum_assigned(ENUM_COPILOT_DOME)

    local function refresh_axis_assignments()
        has_radio = is_enum_assigned(ENUM_RADIO_LIGHT)
        has_panel = is_enum_assigned(ENUM_PANEL_LIGHT)
        has_ped   = is_enum_assigned(ENUM_PEDESTAL_LT)
        has_glare = is_enum_assigned(ENUM_GLARESHIELD)
        has_pdome = is_enum_assigned(ENUM_PILOT_DOME)
        has_cdome = is_enum_assigned(ENUM_COPILOT_DOME)
    end

    -- =========================================================================
    -- 8. CONTINUOUS UPDATE LOOP (AUTO-SYNC + UI AXES + HOT-PLUG HID SERVO)
    -- =========================================================================
    function update_c172_panel()
        -- Detect flight reset or airport reposition
        if flight_time < last_flight_time or (flight_time < 1.0 and last_flight_time > 2.0) then
            synced = false
            frame_delay = 0
            last_servo_byte = -1
            refresh_axis_assignments()
        end
        last_flight_time = flight_time

        -- Auto-sync switches ONCE 30 frames after load/reposition using UI-bound buttons
        if not synced then
            frame_delay = frame_delay + 1
            if frame_delay >= 30 then
                sync_command_switches("FlyWithLua/C172/cabin_heat_on",     c172_cabin_heat_off,     c172_cabin_heat_on)
                sync_command_switches("FlyWithLua/C172/cabin_air_on",      c172_cabin_air_off,      c172_cabin_air_on)
                sync_command_switches("FlyWithLua/C172/alt_static_air_on", c172_alt_static_air_off, c172_alt_static_air_on)
                sync_command_switches("FlyWithLua/C172/carb_heat_on",      c172_carb_heat_off,      c172_carb_heat_on)
                synced = true
            end
        end

        -- Mirror UI-assigned Cowl Flaps 1..6 axes to C172 lighting knobs
        if has_radio then radio_lt        = read_mapped_pot(ENUM_RADIO_LIGHT)  end
        if has_panel then panel_lt        = read_mapped_pot(ENUM_PANEL_LIGHT)  end
        if has_ped   then pedestal_lt     = read_mapped_pot(ENUM_PEDESTAL_LT)  end
        if has_glare then glareshield_lt  = read_mapped_pot(ENUM_GLARESHIELD)  end
        if has_pdome then pilot_dome_lt   = read_mapped_pot(ENUM_PILOT_DOME)   end
        if has_cdome then copilot_dome_lt = read_mapped_pot(ENUM_COPILOT_DOME) end

        -- If disconnected, poll once every ~120 frames (~2 seconds) to avoid frame stutters
        if hid_dev == nil then
            reconnect_timer = reconnect_timer + 1
            if reconnect_timer >= 120 then
                reconnect_timer = 0
                if connect_flap_hid(true) then
                    refresh_axis_assignments()
                end
            end
            return
        end

        -- Send 64-byte USB HID Output Report when flap position changes
        local ratio = flap_ratio
        if INVERT_SERVO then ratio = 1.0 - ratio end
        local servo_byte = math.floor(SERVO_MIN + (ratio * (SERVO_MAX - SERVO_MIN)) + 0.5)

        if servo_byte ~= last_servo_byte then
            if send_flap_hid(servo_byte) then
                last_servo_byte = servo_byte
            end
        end
    end

    do_every_frame("update_c172_panel()")

    -- Close the HID handle cleanly when scripts reload or X-Plane exits
    do_on_exit("if hid_dev ~= nil then pcall(hid_close, hid_dev) hid_dev = nil end")

    -- =========================================================================
    -- 9. REGISTER COMMANDS FOR X-PLANE'S JOYSTICK MENU
    -- =========================================================================
    create_command("FlyWithLua/C172/cabin_heat_on",      "C172 Cabin Heat On",      "c172_cabin_heat_on()",      "", "")
    create_command("FlyWithLua/C172/cabin_heat_off",     "C172 Cabin Heat Off",     "c172_cabin_heat_off()",     "", "")
    create_command("FlyWithLua/C172/cabin_air_on",       "C172 Cabin Air On",       "c172_cabin_air_on()",       "", "")
    create_command("FlyWithLua/C172/cabin_air_off",      "C172 Cabin Air Off",      "c172_cabin_air_off()",      "", "")
    create_command("FlyWithLua/C172/alt_static_air_on",  "C172 Alt Static Air On",  "c172_alt_static_air_on()",  "", "")
    create_command("FlyWithLua/C172/alt_static_air_off", "C172 Alt Static Air Off", "c172_alt_static_air_off()", "", "")
    create_command("FlyWithLua/C172/carb_heat_on",       "C172 Carb Heat On",       "c172_carb_heat_on()",       "", "")
    create_command("FlyWithLua/C172/carb_heat_off",      "C172 Carb Heat Off",      "c172_carb_heat_off()",      "", "")
end






