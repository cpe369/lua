## TPM Console setup and configuration

## Assembly

1. Remove back of trim unit

![alt text](img/Assembly1.jpg)

2. slide onto fuel selector

![alt text](img/Assembly2.jpg)

3. slide TPM Console on to trim

![alt text](img/Assembly3.jpg)

4. reattach Trim back

## Requirements

- X-Plane 12
- The [FlyWithLua](https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-11-12-win-lin-mac/) plugin


## Installation
> Connect Controllers, install FlywithLua plugin, Lua scripts, joystick config files prior to launching X-Plane

# Connect Controllers to computer.


>## **Optional Step**
> - Verify controllers are connected by pressing the windows key and typing usb in the search bar. 
> ![alt text](<img/USB_Start Menu.png>)
> - Click on Set up USB game controllers The controllers will show up in the dialog. 
> ![alt text](img/GameControllersDialog.png)
> - Select a device and click properties 
> ![[GameControllersProperties.png]]
> - Individual Axes and buttons can be tested.


# Install Fly with Lua plugin

> Lua scripts are required to map joysticks controls to simulator varibles that are not available by default. They are also needed to sync flap and trim indication servos.  By default the servos are driven by the controller independently until the script is started.    

Download zip file from here:
[https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-11-12-win-lin-mac/](https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-11-12-win-lin-mac/)

![alt text](img/FlywithLuaSite.png)

Unzip downloaded file to C:\Program Files (x86)\Steam\steamapps\common\X-Plane 12\Resources\plugins

> Your path to X-Plane may different depending on orginal installation path

![alt text](img/XplanePluginDirectory.png)

# Install Lua Scripts

Go to the scripts folder in the FlywithLua directory

![[ScriptDirectory.png]]

Download the following lua files and place into the scripts directory

[c172_fuel_selector.lua](lua_scripts/c172_fuel_selector.lua)

[c172_panel_sync.lua](lua_scripts/c172_panel_sync.lua)

[trim_indicator_hid.lua](lua_scripts/trim_indicator_hid.lua)


# Joystick Configuration
> *.joy files are a default configuration file.  Due to the way that individual computers map axes and buttons they do not always line up as intended. Adding these files are not required but if they line up it will simplify axis and button assignment. We will verify in the next step

Download the folowing joystick configuration files and place into C:\Program Files (x86)\Steam\steamapps\common\X-Plane 12\Resources\joystick configs.

[ThreeHoundsDesign_Cessna_TPM.joy](Joystick_Config/ThreeHoundsDesign_Cessna_TPM.joy)

[ThreeHoundsDesign_Trim.joy](Joystick_Config/ThreeHoundsDesign_Trim.joy)

[ThreeHoundsDesign_Fuel_Selector.joy](Joystick_Config/ThreeHoundsDesign_Fuel_Selector.joy)

# Verify Setup

Launch X-Plane or reload FlyWithLua scripts if already running.

## TPM Console

> Simulator limitations
> X-plane does not allow you to create new axis names. The Lua script maps the light control variables to preexisting names. The C172 does not have cowl flaps so those were used. This may need to be adjusted for other aircraft 


|  AXES  | X-Plane Assignment | Variable          |
| ------ | ------------------ | ----------------- |
| AXIS 0 | Cowl flaps 4       | Radio light       |
| AXIS 1 | Cowl flaps 3       | Panel light       |
| AXIS 2 | Cowl flaps 1       | Glareshield Light |
| AXIS 3 | Cowl flaps 2       | Pedestal Light    |
| AXIS 4 | Mixture 1          |                   |
| AXIS 5 | Prop 1             |                   |
| AXIS 6 | Throttle           |                   |


| Button | Variable               |
| ------ | ---------------------- |
| Btn0   | Flaps retract fully    |
| Btn1   | Flaps 1st detent       |
| Btn2   | Flaps 2nd detent       |
| Btn3   | Flaps extend fully     |
| Btn4   | C172 Cabin Air Off     |
| Btn5   | C172 Cabin Heat Off    |
| Btn6   | Alt Static Air Off     |
| Btn7   | C172 Carb Heat Off     |
| Btn8   | C172 Cabin Air On      |
| Btn9   | C172 Cabin Heat On     |
| Btn10  | C172 Alt Static Air On |
| Btn11  | C172 Carb Heat On      |


## Trim

|        | X-Plane Assignment |
| ------ | ------------------ |
| AXIS 0 | Elevator Trim      |

## Fuel Selector

| Button | Variable        |
| ------ | --------------- |
| Btn0   | C172 Fuel Right |
| Btn1   | C172 Fuel Both  |
| Btn2   | C172 Fuel Left  |
| Btn3   | C172 Fuel ON    |
| Btn4   | C172 Fuel OFF   |


>Pulling the red fuel shutoff knob with your mouse in X-Plane's default Cessna 172 triggers sim/starters/shut_down, which cuts fuel, turns the ignition key/magnetos to OFF, pulls mixture to cutoff and shutting off the fuel valve at the same time. So clicking it acts as a single-click emergency/quick engine shutdown. The lua script button assignment only cuts fuel. The control in the game will not animate. 

### !End of Setup and Installation

---


> # Detailed Script Behavior 

# C172 X-Plane Lua Scripts

FlyWithLua scripts for synchronizing X-Plane 12 Cessna 172 controls with custom USB HID hardware and joystick panel controls.

## Scripts

### `c172_fuel_selectorl.lua`

Adds C172 fuel-selector commands and remembers the selected tank state.

| Command | Description |
| --- | --- |
| `FlyWithLua/C172/Select_Left` | Select the left fuel tank |
| `FlyWithLua/C172/Select_Both` | Select both fuel tanks |
| `FlyWithLua/C172/Select_Right` | Select the right fuel tank |
| `FlyWithLua/C172/Fuel_On` | Restore the previous tank selection |
| `FlyWithLua/C172/Fuel_Off` | Close the fuel selector |

The script defaults to **Both** and restores the last selected Left, Both, or Right position when Fuel On is used.

### `c172_panel_sync.lua`

Provides C172 panel synchronization for:

- Cabin heat
- Cabin air
- Alternate static air
- Carburetor heat
- Radio, panel, pedestal, glareshield, and dome lighting
- A flap-position servo connected over raw USB HID

The script detects C172 aircraft by ICAO or aircraft filename and does not run for other aircraft.

#### Flap HID device

- Vendor ID: `0x2341`
- Product ID: `0x8033`
- Usage page: `0xFFC0`
- Report size: 64 bytes

The flap servo report starts with report ID `0x00`, command `0x01`, and a servo value from `0` to `100`. The remaining bytes are padded with zeroes.

#### X-Plane joystick axes

In X-Plane's joystick assignment menu, assign the following Cowl Flaps enum values to six potentiometers:

| Enum | X-Plane control |
| --- | --- |
| `57` | Radio lighting |
| `58` | Panel lighting |
| `59` | Pedestal lighting |
| `60` | Glareshield lighting |
| `61` | Pilot dome lighting |
| `62` | Copilot dome lighting |

The script polls X-Plane's joystick profile settings for UI button assignments and uses them to synchronize cabin heat, cabin air, alternate static air, and carburetor heat after loading or repositioning the aircraft.

### `trim_indicator_hid.lua`

Mirrors X-Plane's elevator trim position to a servo or trim indicator over raw USB HID.

- Vendor ID: `0x2341`
- Product ID: `0x8032`
- Usage page: `0xFFC0`
- Report size: 64 bytes

The script sends the elevator trim value as a little-endian IEEE 754 float between `-1.0` and `1.0`. The trim report starts with report ID `0x00`, command `0x01`, and four float bytes. The remaining bytes are padded with zeroes.



## Configuration

Adjust these values near the top of each script when your hardware differs:

- HID vendor and product IDs
- HID usage page
- Servo minimum and maximum values
- `INVERT_SERVO` or `INVERT_TRIM`
- X-Plane joystick enum assignments

The panel script uses joystick enum values `57` through `62` for lighting potentiometers. Verify assignments in X-Plane after changing these values.

## USB HID Protocol

Both HID reports use a 64-byte output report:

```text
Flap report:
byte 0  report ID = 0x00
byte 1  command   = 0x01
byte 2  servo     = 0-100
bytes 3-64        = 0

Trim report:
byte 0  report ID = 0x00
byte 1  command   = 0x01
bytes 2-5         = little-endian IEEE 754 float (-1.0 to 1.0)
bytes 6-64        = 0
```

Both devices have a 2-second reconnection poll interval. The trim script also performs a periodic HID health check.

## Notes

- HID connections are reopened automatically after unplugging or reconnecting a device.
- Flight resets and airport repositioning trigger a panel or trim synchronization.
- Existing X-Plane joystick button and axis assignments are used for switch and lighting integration.
- The flap and trim scripts are intended for custom hardware using raw HID.
