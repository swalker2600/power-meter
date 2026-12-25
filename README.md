# power-meter

A Wi-Fi DC power meter built on an ESP8266 and a TI INA228 current/voltage sensor, with a 3D-printable enclosure.

Part of the [Vortex Cooler](https://github.com/swalker2600/vortex-cooler) project.

![license](https://img.shields.io/badge/license-GPLv3-blue)

![The power meter in its enclosure](images/power-meter.jpg)

It measures bus voltage and current twice a second, and works out power, load resistance and energy used (Wh). Readings are shown on a small OLED and on a web dashboard with live charts that any phone or computer on the same network can open.

## Features

- Voltage, current, power, resistance and watt hours on a 1.3" 128x64 OLED
- Web dashboard with live charts, updated over a WebSocket
- Reset the Wh counter from the dashboard
- `/api/power` returns the latest readings as JSON (`voltage`, `current`, `power`, `resistance`, `wattHours`) for other boards to poll
- Wh total is saved to flash every 10 minutes, so it survives a power cycle
- Wi-Fi credentials in a local `secrets.h` that is never committed, with a setup page on your phone as a fallback
- XT60 in and out, up to 25 A with a 2 mΩ shunt

## Hardware

| Part | Notes |
|---|---|
| ESP8266 board | NodeMCU, Wemos D1 mini or similar |
| INA228/226 breakout | I2C address `0x41` (change `SENSOR_ADDRESS` if yours differs) |
| Shunt resistor | 2 mΩ (`SHUNT_OHMS`), sized for `MAX_CURRENT_AMPS` = 25 A |
| 1.3" SH1106 OLED | 128x64, I2C address `0x3C` |
| 2 x XT60 male | power in / power out |

The INA sensor and the OLED share the I2C bus on the ESP8266's default pins (SDA = GPIO4/D2, SCL = GPIO5/D1).

By default the INA breakout boards can not support 25 amps.  You normally have to change the shunt resistor.  I used a 2 watt / 0.002 Ohm.  If you can find one with a 0.002 or 0.001 ohm resistor buy that, if not you need a hot air rework station to replace the SMD resistor.  Once the reistor is changed make a thick solder bridge between it and the incoming and outgoing power wires.  Don't use the screw terminals, the circuit board traces won't handle 25 amps.

<p>
  <img src="images/inside.jpg" width="380" alt="Inside the meter: INA228 and XT60 wiring in the base, microcontroller and OLED in the lid">
  <img src="images/shunt.jpg" width="380" alt="Close-up of the INA228 with the shunt soldered straight to the power wires">
</p>

I used an INA228 because that's what I had at the time, you can also use the INA226. Change the define at the top of the source code:

```
//#define SENSOR_INA228
#define SENSOR_INA226
```

The INA226 is limited to 36 V on the bus and 81.9 mV across the shunt at full scale (`MAX_CURRENT_AMPS * SHUNT_OHMS`). 25 A through 0.002 ohm is 50 mV, so that works with either chip.

Each reading is the sensor's own average of 512 short conversions, about 300 ms in all (`configureAveraging()`). That keeps readings steady on a line feeding a PWM switcher, where single 1 ms conversions would land on a different part of each on/off cycle and jump around.

## Firmware

The sketch is in [`firmware/power-meter`](firmware/power-meter).

### Libraries

Install these with the Arduino Library Manager:

- [INA228](https://github.com/RobTillaart/INA228) or [INA226](https://github.com/RobTillaart/INA226) by Rob Tillaart, whichever you use
- [Adafruit SH110X](https://github.com/adafruit/Adafruit_SH110X) and Adafruit GFX
- [ESPAsyncWebServer](https://github.com/ESP32Async/ESPAsyncWebServer) and [ESPAsyncTCP](https://github.com/ESP32Async/ESPAsyncTCP)

You also need the [ESP8266 Arduino core](https://github.com/esp8266/Arduino).

### Build and upload

Open `firmware/power-meter/power-meter.ino` in the Arduino IDE, pick your ESP8266 board and upload. Or with `arduino-cli`:

```
arduino-cli compile -b esp8266:esp8266:nodemcuv2 firmware/power-meter
arduino-cli upload  -b esp8266:esp8266:nodemcuv2 -p /dev/ttyUSB0 firmware/power-meter
```

### Wi-Fi

Copy `firmware/power-meter/secrets.h.example` to `secrets.h` and fill in your network before you build. `secrets.h` is not committed.

At boot the meter joins that network at the static IP `192.168.8.54` (gateway and DNS `192.168.8.1`). Change `STATIC_IP` at the top of the sketch to suit your network, or set `USE_STATIC_IP` to 0 for DHCP. Its dashboard is then at <http://192.168.8.54>.

If that network can't be reached within 15 seconds, the meter tries a network saved from the setup page (with DHCP), and if that fails too it starts setup mode.

### Updates over Wi-Fi

1. Add `#define OTA_PASSWORD "your-update-password"` to `secrets.h`. Without that line, updates over Wi-Fi are off.
2. Upload once over USB, then press the reset button once. The first update over Wi-Fi can fail to restart the board if you skip the reset.
3. From then on, pick the `power-meter` network port in the Arduino IDE and upload as usual. It asks for the password.

Nothing is measured during an update, and the Wh total is saved before the restart. If an update fails, the old firmware keeps running. Updates are off in setup mode, because that access point has no password.

### Setup mode

1. With no reachable network the meter starts an open access point called **PowerMeter**.
2. Connect to it with your phone and open <http://192.168.4.1>.
3. Enter your Wi-Fi name and password and press **Save and restart**.
4. The meter restarts, joins your network and shows "Connected" on the OLED. Its IP address is printed on the serial monitor (115200 baud); you can also find it in your router's client list.


### Dashboard

Open the meter's IP address in a browser to see live charts of volts, amps, watts and watt hours.

![Web dashboard](images/dashboard.png)

Chart.js is built into the firmware (gzipped, about 70 KB of flash), so the dashboard works with no internet connection.

To update Chart.js, download a new `chart.umd.js` and run `tools/embed_chartjs.py path/to/chart.umd.js` to regenerate `firmware/power-meter/chart_js.h`.

## Enclosure

The enclosure is in [`enclosure`](enclosure) and was made with my [HD Project Box Builder](https://github.com/swalker2600/HDHingeBox) for OpenSCAD. It is a hinged box with magnet closers, an OLED window in the lid, an XT60 port on each end and a USB slot for the microcontroller.

![Enclosure render: closed, and laid out for printing](images/enclosure.png)

1. Install the [HDHingeBox](https://github.com/swalker2600/HDHingeBox) library (clone it and link it into your OpenSCAD library folder as `HDHingeBox`), then open `enclosure/power-meter-enclosure.scad` in [OpenSCAD](https://openscad.org/).
2. Render (F6) and export STL. With `inplace = false` the lid and base are laid out side by side for printing.

Hardware: two M3 x 25 mm screws for the hinges and four 6 mm x 3 mm magnets for the lid (two in the lid, two in the base).

See the HDHingeBox README for the full list of options, cutouts and addons if you want to change the layout.

## License

GNU GPL v3. See [LICENSE](LICENSE).

The embedded copy of [Chart.js](https://www.chartjs.org) in `chart_js.h` is MIT licensed by the Chart.js Contributors.
