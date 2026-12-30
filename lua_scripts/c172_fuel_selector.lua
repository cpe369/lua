dataref("fuel_sel", "sim/cockpit2/fuel/fuel_tank_selector", "readonly")
local last_cmd = "sim/fuel/fuel_selector_all" -- Defaults to Both

function c172_select_left()
    last_cmd = "sim/fuel/fuel_selector_lft"
    command_once("sim/fuel/fuel_selector_lft")
end

function c172_select_both()
    last_cmd = "sim/fuel/fuel_selector_all"
    command_once("sim/fuel/fuel_selector_all")
end

function c172_select_right()
    last_cmd = "sim/fuel/fuel_selector_rgt"
    command_once("sim/fuel/fuel_selector_rgt")
end

function c172_fuel_on()
    command_once(last_cmd) -- Restores Left, Both, or Right AND moves the 3D lever
end

function c172_fuel_off()
    command_once("sim/fuel/fuel_selector_none") -- Cuts fuel flow
end

create_command("FlyWithLua/C172/Select_Left", "C172 Fuel Left", "c172_select_left()", "", "")
create_command("FlyWithLua/C172/Select_Both", "C172 Fuel Both", "c172_select_both()", "", "")
create_command("FlyWithLua/C172/Select_Right", "C172 Fuel Right", "c172_select_right()", "", "")
create_command("FlyWithLua/C172/Fuel_On", "C172 Fuel ON", "c172_fuel_on()", "", "")
create_command("FlyWithLua/C172/Fuel_Off", "C172 Fuel OFF", "c172_fuel_off()", "", "")
