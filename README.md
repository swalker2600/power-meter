# power-meter

A Wi-Fi DC power meter built on an ESP8266 and a TI INA228 current/voltage sensor, with a 3D-printable enclosure.

![license](https://img.shields.io/badge/license-GPLv3-blue)

![The power meter in its enclosure](images/power-meter.jpg)

It measures bus voltage and current twice a second, and works out power, load resistance and energy used (Wh). Readings are shown on a small OLED and on a web dashboard with live charts that any phone or computer on the same network can open.

## Features

- Voltage, current, power, resistance and watt hours on a 1.3" 128x64 OLED
- Web dashboard with live charts, updated over a WebSocket
- Reset the Wh counter from the dashboard
- Wh total is saved to flash every 10 minutes, so it survives a power cycle
- Wi-Fi setup from your phone: no credentials in the code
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

### First start / Wi-Fi setup

1. Power the meter. With no saved network it starts an open access point called **PowerMeter**.
2. Connect to it with your phone and open <http://192.168.4.1>.
3. Enter your Wi-Fi name and password and press **Save and restart**.
4. The meter restarts, joins your network and shows "Connected" on the OLED. Its IP address is printed on the serial monitor (115200 baud); you can also find it in your router's client list.

If the saved network can't be reached within 15 seconds, the meter falls back to setup mode, so you can change networks the same way.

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
