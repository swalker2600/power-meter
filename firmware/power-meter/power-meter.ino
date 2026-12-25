/*
  Wi-Fi DC power meter
  copyright 2026 by steve walker
  released under the GNU GPL v3

  ESP8266 + INA228 (or INA226) power monitor with a 128x64 SH1106 OLED and a live
  web dashboard.

  - Samples bus voltage and current every SAMPLE_INTERVAL_MS, computes
    power and load resistance, and integrates energy in watt hours.
  - Shows the readings on the OLED.
  - Serves a web page with live charts; readings are pushed to the
    browser over a WebSocket (/ws).  The page can reset the Wh counter.
    Chart.js is built into the firmware, so no internet is needed.
  - The meter first joins the network in secrets.h (WIFI_SSID /
    WIFI_PASSWORD) at the static address STATIC_IP (set USE_STATIC_IP to
    0 for DHCP).  If that fails it tries a network saved from the setup
    page, and if that fails too it starts an open access point called
    "PowerMeter" with a setup page at http://192.168.4.1.
  - The Wh total and any network saved from the setup page are kept in
    EEPROM (flash).
  - Updates over Wi-Fi: define OTA_PASSWORD in secrets.h, upload once over
    USB, press the reset button once, then pick the "power-meter" network
    port in the Arduino IDE.
*/

#include <Adafruit_GFX.h>
#include <Adafruit_SH110X.h>
#include <Arduino.h>
#include <ArduinoOTA.h>
#include <EEPROM.h>
#include <ESP8266WiFi.h>
#include <ESP8266mDNS.h>
#include <ESPAsyncTCP.h>
#include <ESPAsyncWebServer.h>
#include <Wire.h>

#include "health.h"

// INA228 die temperature, the meter board's temperature (the ESP8266 has no
// sensor of its own). NAN with an INA226.
float boardTempC = NAN;

// ---------------------------------------------------------------------
// current sensor: uncomment exactly one
// ---------------------------------------------------------------------
//
// INA228: 20-bit, bus voltage up to 85 V
// INA226: 16-bit, bus voltage up to 36 V, shunt voltage at full scale
//         (MAX_CURRENT_AMPS * SHUNT_OHMS) must be <= 81.9 mV

#define SENSOR_INA228
// #define SENSOR_INA226

#if defined( SENSOR_INA228 ) && defined( SENSOR_INA226 )
#error "Define only one of SENSOR_INA228 or SENSOR_INA226"
#elif defined( SENSOR_INA228 )
#include <INA228.h>
typedef INA228 PowerSensor;
#define SENSOR_NAME "INA228"
#elif defined( SENSOR_INA226 )
#include <INA226.h>
typedef INA226 PowerSensor;
#define SENSOR_NAME "INA226"
#else
#error "Define SENSOR_INA228 or SENSOR_INA226"
#endif

// The web pages live in their own header.  The Arduino IDE tries to
// generate prototypes from JavaScript functions inside a string, so
// keeping the HTML out of the .ino works around that.
#include "chart_js.h" // gzipped Chart.js, served at /chart.umd.js
#include "html.h"

// Wi-Fi network: WIFI_SSID and WIFI_PASSWORD live in secrets.h, which git
// ignores. Copy secrets.h.example to secrets.h and fill them in.
#include "secrets.h"

// Name of the network port in the Arduino IDE, also http://power-meter.local
// when updates over Wi-Fi are on.
const char *HOSTNAME = "power-meter";

// Static IP, used on the secrets.h network. Set USE_STATIC_IP to 0 for DHCP.
#define USE_STATIC_IP 1
IPAddress STATIC_IP( 192, 168, 8, 54 );
IPAddress STATIC_GATEWAY( 192, 168, 8, 1 );
IPAddress STATIC_SUBNET( 255, 255, 255, 0 );
IPAddress STATIC_DNS( 192, 168, 8, 1 );

// ---------------------------------------------------------------------
// hardware / configuration
// ---------------------------------------------------------------------

constexpr uint8_t DISPLAY_ADDRESS = 0x3C;
constexpr uint8_t SENSOR_ADDRESS = 0x41; // INA228/INA226 I2C address, change to match your board
constexpr float SHUNT_OHMS = 0.002f;
constexpr float MAX_CURRENT_AMPS = 25.0f;

constexpr uint32_t SAMPLE_INTERVAL_MS = 500;
constexpr uint32_t WH_SAVE_INTERVAL_MS = 10UL * 60UL * 1000UL; // save Wh every 10 minutes
constexpr uint32_t WIFI_TIMEOUT_MS = 15000;
constexpr size_t EEPROM_BYTES = 256;

const char *SETUP_AP_NAME = "PowerMeter"; // open access point used for setup

// Common 128x64 SH1106 I2C display.
Adafruit_SH1106G display( 128, 64, &Wire, -1 );
PowerSensor ina( SENSOR_ADDRESS );

AsyncWebServer server( 80 );
AsyncWebSocket ws( "/ws" );

// ---------------------------------------------------------------------
// state
// ---------------------------------------------------------------------

bool sensorReady = false;
uint32_t lastSampleMs = 0;
uint32_t lastWhSaveMs = 0;
uint32_t lastSampleForWhMs = 0;

float voltage = 0.0f;
float current = 0.0f;
float power = 0.0f;
float resistance = 0.0f;
double wattHours = 0.0;

char essid[33];    // up to 32 SSID bytes + '\0'
char password[64]; // up to 63 password bytes + '\0'

bool setupPortal = false;
bool restartPending = false;
uint32_t restartAt = 0;

// ---------------------------------------------------------------------
// non-volatile storage
// ---------------------------------------------------------------------

struct nvData {
    uint32_t magic;
    char essid[33];
    char password[64];
    double wattHours;
};

// Change the magic whenever the layout of nvData changes.
constexpr uint32_t EEPROM_MAGIC = 0x57484D32; // "WHM2"

void loadNVData() {
    nvData saved{};
    EEPROM.get( 0, saved );

    if( saved.magic == EEPROM_MAGIC ) {
        // Force termination in case EEPROM contains malformed data.
        saved.essid[sizeof( saved.essid ) - 1] = '\0';
        saved.password[sizeof( saved.password ) - 1] = '\0';

        strncpy( essid, saved.essid, sizeof( essid ) - 1 );
        essid[sizeof( essid ) - 1] = '\0';

        strncpy( password, saved.password, sizeof( password ) - 1 );
        password[sizeof( password ) - 1] = '\0';

        wattHours = ( isfinite( saved.wattHours ) && saved.wattHours >= 0.0 ) ? saved.wattHours : 0.0;

        Serial.printf( "Saved SSID: %s\n", essid );
    } else {
        essid[0] = '\0';
        password[0] = '\0';
        wattHours = 0.0;
    }
}

void saveNVData() {
    nvData saved{};
    saved.magic = EEPROM_MAGIC;
    strncpy( saved.essid, essid, sizeof( saved.essid ) - 1 );
    strncpy( saved.password, password, sizeof( saved.password ) - 1 );
    saved.wattHours = wattHours;

    EEPROM.put( 0, saved );
    bool committed = EEPROM.commit();
    Serial.printf( "EEPROM commit: %s; saved SSID: '%s'\n", committed ? "OK" : "FAILED", essid );

    lastWhSaveMs = millis();
}

// ---------------------------------------------------------------------
// measurement and display
// ---------------------------------------------------------------------

void readSensor() {
    if( !sensorReady )
        return;

    const uint32_t now = millis();
    const uint32_t elapsedMs = lastSampleForWhMs ? now - lastSampleForWhMs : 0;
    lastSampleForWhMs = now;

    // Round to mV / mA.
    voltage = round( ina.getBusVoltage() * 1000.0 ) / 1000.0;
#if defined( SENSOR_INA228 )
    boardTempC = ina.getTemperature(); // the INA228's die, on the meter board
#endif
    current = round( ina.getCurrent() * 1000.0 ) / 1000.0;

    // Ignore noise around zero.
    if( fabsf( current ) < 0.005f )
        current = 0.0f;

    power = voltage * current;
    resistance = ( fabsf( current ) > 0.0001f ) ? fabsf( voltage / current ) : 0.0f;

    // Integrate power in Wh.  Signed power allows net energy to decrease
    // if the measured current reverses direction.
    if( elapsedMs > 0 ) {
        wattHours += (double)power * ( (double)elapsedMs / 3600000.0 );
    }
}

void updateDisplay() {
    char line[32];

    display.clearDisplay();
    display.setTextSize( 1 );
    display.setTextColor( SH110X_WHITE );

    snprintf( line, sizeof( line ), "V: %.3f V", voltage );
    display.setCursor( 0, 0 );
    display.println( line );

    snprintf( line, sizeof( line ), "I: %.3f A", current );
    display.setCursor( 0, 11 );
    display.println( line );

    snprintf( line, sizeof( line ), "P: %.3f W", power );
    display.setCursor( 0, 22 );
    display.println( line );

    snprintf( line, sizeof( line ), "R: %.2f ohm", resistance );
    display.setCursor( 0, 33 );
    display.println( line );

    snprintf( line, sizeof( line ), "Energy: %.3f Wh", wattHours );
    display.setCursor( 0, 44 );
    display.println( line );

    snprintf( line, sizeof( line ), "Free RAM: %lu bytes", (unsigned long)ESP.getFreeHeap() );
    display.setCursor( 0, 55 );
    display.println( line );

    display.display();
}

void showMessage( const char *msg ) {
    display.clearDisplay();
    display.setCursor( 0, 0 );
    display.print( msg );
    display.display();
}

// ---------------------------------------------------------------------
// web server / WebSocket
// ---------------------------------------------------------------------

void handleWebSocketMessage( void *arg, uint8_t *data, size_t len ) {
    AwsFrameInfo *info = (AwsFrameInfo *)arg;

    // Only handle complete, single-frame text messages.
    if( info->final && info->index == 0 && info->len == len && info->opcode == WS_TEXT ) {
        if( len == strlen( "resetWattHours" ) && memcmp( data, "resetWattHours", len ) == 0 ) {
            wattHours = 0.0;
        }
    }
}

void onWebSocketEvent( AsyncWebSocket *server, AsyncWebSocketClient *client, AwsEventType type, void *arg, uint8_t *data, size_t len ) {
    if( type == WS_EVT_DATA ) {
        handleWebSocketMessage( arg, data, len );
    }
}

// The latest readings as JSON, for the WebSocket and /api/power.
void powerJson( char *json, size_t size ) {
    snprintf( json, size,
              "{\"voltage\":%.3f,\"current\":%.3f,\"power\":%.3f,"
              "\"resistance\":%.3f,\"wattHours\":%.6f}",
              voltage, current, power, resistance, wattHours );
}

// Push the latest readings to every connected browser as JSON.
void sendPowerData() {
    char json[200];
    powerJson( json, sizeof( json ) );
    ws.textAll( json );
}

void setupWebServer() {
    ws.onEvent( onWebSocketEvent );
    server.addHandler( &ws );

    // In setup mode "/" is the Wi-Fi form, otherwise the dashboard.
    server.on( "/", HTTP_GET, []( AsyncWebServerRequest *request ) { request->send_P( 200, "text/html", setupPortal ? setup_html : index_html ); } );

    // Chart.js, stored gzipped in flash.  Browsers unzip it themselves.
    server.on( "/chart.umd.js", HTTP_GET, []( AsyncWebServerRequest *request ) {
        AsyncWebServerResponse *response = request->beginResponse( 200, "application/javascript", chart_js_gz, chart_js_gz_len );
        response->addHeader( "Content-Encoding", "gzip" );
        response->addHeader( "Cache-Control", "max-age=86400" );
        request->send( response );
    } );

    // The latest readings as JSON, for other boards to poll (the same data
    // the WebSocket pushes).
    server.on( "/api/power", HTTP_GET, []( AsyncWebServerRequest *request ) {
        char json[200];
        powerJson( json, sizeof( json ) );
        String out( json );
        out.remove( out.length() - 1 ); // the closing brace
        out += F( ",\"health\":" );
        out += healthJson( boardTempC );
        out += '}';
        request->send( 200, "application/json", out );
    } );

    // Wi-Fi setup form target.
    server.on( "/save", HTTP_POST, []( AsyncWebServerRequest *request ) {
        if( !request->hasParam( "ssid", true ) || !request->hasParam( "password", true ) ) {
            request->send( 400, "text/plain", "Missing network name or password." );
            return;
        }

        String newSsid = request->getParam( "ssid", true )->value();
        String newPassword = request->getParam( "password", true )->value();

        if( newSsid.length() == 0 || newSsid.length() > 32 || newPassword.length() > 63 ) {
            request->send( 400, "text/plain", "SSID or password is too long." );
            return;
        }

        newSsid.toCharArray( essid, sizeof( essid ) );
        newPassword.toCharArray( password, sizeof( password ) );

        saveNVData();

        request->send( 200, "text/html", "<p>Settings saved. The device is restarting.</p>" );

        // Restart from loop() so the response can be sent first.
        restartPending = true;
        restartAt = millis() + 1000;
    } );

    server.begin();
}

// ---------------------------------------------------------------------
// Wi-Fi
// ---------------------------------------------------------------------

// Try one network.  Returns true when connected.
bool connectToWiFi( const char *ssid, const char *pass, bool staticIp ) {
    if( ssid[0] == '\0' )
        return false;

    char msg[64];
    snprintf( msg, sizeof( msg ), "Connecting to %s", ssid );
    showMessage( msg );
    delay( 1000 );

    WiFi.disconnect();
    WiFi.mode( WIFI_STA );
    if( staticIp ) {
        if( !WiFi.config( STATIC_IP, STATIC_GATEWAY, STATIC_SUBNET, STATIC_DNS ) ) {
            Serial.println( "Static IP setup failed; using DHCP." );
        }
    } else {
        // Back to DHCP for a network saved from the setup page.
        WiFi.config( IPAddress( 0, 0, 0, 0 ), IPAddress( 0, 0, 0, 0 ), IPAddress( 0, 0, 0, 0 ) );
    }
    WiFi.begin( ssid, pass );
    Serial.printf( "Connecting to Wi-Fi: %s", ssid );

    const uint32_t startMs = millis();
    while( WiFi.status() != WL_CONNECTED && millis() - startMs < WIFI_TIMEOUT_MS ) {
        snprintf( msg, sizeof( msg ), "Trying %s (%lus)", ssid, (unsigned long)( ( millis() - startMs ) / 1000 ) );
        showMessage( msg );
        delay( 100 );
        Serial.print( "." );
    }
    Serial.println();

    return WiFi.status() == WL_CONNECTED;
}

// Start an open access point that serves the Wi-Fi setup page.
void startSetupPortal() {
    showMessage( "Setup Mode\nConnect to essid PowerMeter with no password\nhttp://192.168.4.1" );
    delay( 1000 );

    Serial.println( "Wi-Fi connection failed; starting setup AP." );

    WiFi.disconnect();
    WiFi.mode( WIFI_AP );

    // No password argument means an open access point.
    if( WiFi.softAP( SETUP_AP_NAME ) ) {
        setupPortal = true;
        Serial.print( "Setup AP started. Open http://" );
        Serial.println( WiFi.softAPIP() );
    } else {
        Serial.println( "Failed to start setup AP." );
    }
}

// ---------------------------------------------------------------------
// updates over Wi-Fi
// ---------------------------------------------------------------------

// Off unless secrets.h defines OTA_PASSWORD: without a password anyone on the
// network could replace the firmware. The update runs inside
// ArduinoOTA.handle(), so nothing is measured until it's done. If it fails,
// the old firmware keeps running.
#if defined( OTA_PASSWORD )
constexpr uint16_t OTA_PORT = 8266;
bool otaStarted = false;

void otaBegin() {
    static_assert( sizeof( OTA_PASSWORD ) > 1, "OTA_PASSWORD in secrets.h is empty" );
    ArduinoOTA.setPort( OTA_PORT );
    ArduinoOTA.setHostname( HOSTNAME );
    ArduinoOTA.setPassword( OTA_PASSWORD );
    ArduinoOTA.onStart( []() {
        Serial.println( "Update started" );
        showMessage( "Updating..." );
    } );
    ArduinoOTA.onProgress( []( unsigned int done, unsigned int total ) {
        static uint8_t shown = 255;
        uint8_t pct = 0;
        if( total > 0 )
            pct = (uint8_t)( done * 100ULL / total );
        if( pct / 10 == shown / 10 )
            return; // drawing takes time, so only every 10 %
        shown = pct;
        char msg[24];
        snprintf( msg, sizeof( msg ), "Updating... %u%%", pct );
        showMessage( msg );
    } );
    ArduinoOTA.onEnd( []() {
        saveNVData(); // keep the Wh total
        Serial.println( "Update done, restarting" );
        showMessage( "Update done, restarting" );
    } );
    ArduinoOTA.onError( []( ota_error_t e ) {
        if( e == OTA_AUTH_ERROR )
            Serial.println( "Update failed (wrong password)" );
        else
            Serial.printf( "Update failed (error %u)\n", (unsigned)e );
    } );
    ArduinoOTA.begin(); // also starts mDNS
    otaStarted = true;
    Serial.println( "Updates over Wi-Fi are on" );
}
#endif

// ---------------------------------------------------------------------
// setup / loop
// ---------------------------------------------------------------------

// Each reading is an average over about 300 ms. The sensor's default is one ~1 ms
// conversion, which on a PWM-switched line (a 1 kHz switcher downstream) catches a
// different part of each on/off cycle every time, so readings jump around and don't
// match the true average. Short conversions, not a multiple of 1 ms, spread over a
// few hundred PWM periods fix that. Temperature isn't measured, so it's left out.
void configureAveraging() {
#if defined( SENSOR_INA228 )
    // Temperature too, for the board temperature in "health": a 50 us
    // conversion adds little, 512 x ~0.61 ms = ~310 ms, still inside the
    // 500 ms sample interval.
    ina.setMode( INA228_MODE_CONT_TEMP_BUS_SHUNT );
    ina.setBusVoltageConversionTime( INA228_280_us );
    ina.setShuntVoltageConversionTime( INA228_280_us );
    ina.setTemperatureConversionTime( INA228_50_us );
    ina.setAverage( INA228_512_SAMPLES );
#else
    ina.setBusVoltageConversionTime( INA226_332_us );
    ina.setShuntVoltageConversionTime( INA226_332_us );
    ina.setAverage( INA226_512_SAMPLES ); // 512 x ~0.66 ms = ~340 ms
#endif
}

void setup() {
    Serial.begin( 115200 );
    Serial.println( "starting up..." );

    EEPROM.begin( EEPROM_BYTES );
    loadNVData();

    Wire.begin();

    sensorReady = ina.begin();
    if( sensorReady ) {
        // Sets the sensor's shunt calibration and current range.
        int err = ina.setMaxCurrentShunt( MAX_CURRENT_AMPS, SHUNT_OHMS );
        if( err != 0 ) {
            Serial.printf( SENSOR_NAME " calibration failed (error %d); check SHUNT_OHMS and MAX_CURRENT_AMPS\n", err );
        }
        configureAveraging();
    } else {
        Serial.println( F( SENSOR_NAME " not found; sensor readings will remain zero" ) );
    }

    display.begin( DISPLAY_ADDRESS, true );
    display.setTextSize( 1 );
    display.setTextColor( SH110X_WHITE );
    showMessage( "Starting WiFi..." );

    setupPortal = false;
    // secrets.h network first, then one saved from the setup page.
    const char *joined = nullptr;
    if( connectToWiFi( WIFI_SSID, WIFI_PASSWORD, USE_STATIC_IP ) ) {
        joined = WIFI_SSID;
    } else if( strcmp( essid, WIFI_SSID ) != 0 && connectToWiFi( essid, password, false ) ) {
        joined = essid;
    }

    if( joined ) {
        char msg[48];
        snprintf( msg, sizeof( msg ), "Connected %s", joined );
        showMessage( msg );

        Serial.print( "Connected. IP: " );
        Serial.println( WiFi.localIP() );
#if defined( OTA_PASSWORD )
        otaBegin(); // not in setup mode, that access point is open to anyone
#endif
    } else {
        startSetupPortal();
    }

    setupWebServer();
    Serial.println( "setup() finished." );
}

void loop() {
    const uint32_t now = millis();
    healthTick();
#if defined( OTA_PASSWORD )
    if( otaStarted )
        ArduinoOTA.handle();
#endif

    if( restartPending && static_cast<int32_t>( now - restartAt ) >= 0 ) {
        ESP.restart();
    }

    if( now - lastSampleMs >= SAMPLE_INTERVAL_MS ) {
        lastSampleMs = now;
        readSensor();
        updateDisplay();
        sendPowerData();
    }

    // Avoid wearing out the flash: only save the Wh total periodically.
    if( now - lastWhSaveMs >= WH_SAVE_INTERVAL_MS ) {
        saveNVData();
    }

    ws.cleanupClients();
}
