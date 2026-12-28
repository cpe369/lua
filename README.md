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

## Requirements

- X-Plane 12
- The [FlyWithLua](https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-11-12-win-lin-mac/) plugin
- Lua/FlyWithLua support for HID functions

Some of FlyWithLua's HID helpers may only be available in the NG version. Use the FlyWithLua log to troubleshoot device discovery.

## Installation

1. Install and enable FlyWithLua.
   - download [FlyWithLua](https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-11-12-win-lin-mac/) plugin
   - extract zip file into

   ```text
   X-Plane 12\Resources\plugins\
   ```

2. Copy the `.lua` files from this repository into:

   ```text
   X-Plane 12\Resources\plugins\FlyWithLua\Scripts\
   ```

3. Connect the configured HID devices.
4. Restart X-Plane or reload FlyWithLua scripts.
5. Load the C172 aircraft and confirm the scripts appear in the FlyWithLua log.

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
