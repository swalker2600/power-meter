/*
  Web pages served by the power meter.
  copyright 2026 by steve walker
  released under the GNU GPL v3

  setup_html - Wi-Fi setup form, shown in setup (access point) mode
  index_html - live dashboard; Chart.js is served by the meter itself
               from chart_js.h (/chart.umd.js)
*/

#pragma once
#include <Arduino.h>

const char setup_html[] PROGMEM = R"rawliteral(
<!doctype html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>PowerMeter Wi-Fi Setup</title>
</head>
<body>
  <h1>PowerMeter Wi-Fi Setup</h1>
  <form method="POST" action="/save">
    <label>Wi-Fi network name (SSID):</label><br>
    <input name="ssid" maxlength="32" required><br><br>

    <label>Wi-Fi password (leave blank for an open network):</label><br>
    <input name="password" type="password" maxlength="63"><br><br>

    <button type="submit">Save and restart</button>
  </form>
</body>
</html>
)rawliteral";

const char index_html[] PROGMEM = R"WEBPAGE(
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">

  <script src="/chart.umd.js"></script>

  <style>
    body {
      margin: 0;
      padding: 12px;
      background-color: #111827;
      color: white;
      font-family: Arial, sans-serif;
    }

    h1 {
      text-align: center;
    }

    .chartGrid {
      display: grid;
      grid-template-columns: repeat(2, 1fr);
      gap: 12px;
      max-width: 1400px;
      margin: auto;
    }

    .chartBox {
      height: 280px;
      background-color: #1f2937;
      padding: 10px;
      border-radius: 10px;
    }

    .values {
      display: grid;
      grid-template-columns: repeat(5, 1fr);
      gap: 10px;
      max-width: 1400px;
      margin: 16px auto;
    }

    .valueBox {
      background-color: #1f2937;
      padding: 12px;
      border-radius: 10px;
      text-align: center;
    }

    .valueLabel {
      color: #9ca3af;
      font-size: 14px;
    }

    .valueNumber {
      font-size: 20px;
      font-weight: bold;
      margin-top: 6px;
    }

    button {
      display: block;
      margin: 16px auto;
      padding: 12px 20px;
      border: none;
      border-radius: 8px;
      background-color: #dc2626;
      color: white;
      font-size: 16px;
    }

    @media screen and (max-width: 700px) {
      .chartGrid {
        grid-template-columns: 1fr;
      }

      .values {
        grid-template-columns: repeat(2, 1fr);
      }
    }
  </style>
</head>

<body>
  <h1>Power Monitor</h1>

  <div class="chartGrid">
    <div class="chartBox"><canvas id="voltageChart"></canvas></div>
    <div class="chartBox"><canvas id="currentChart"></canvas></div>
    <div class="chartBox"><canvas id="powerChart"></canvas></div>
    <div class="chartBox"><canvas id="wattHoursChart"></canvas></div>
  </div>

  <div class="values">
    <div class="valueBox">
      <div class="valueLabel">Voltage</div>
      <div class="valueNumber"><span id="voltageValue">0.00</span> V</div>
    </div>

    <div class="valueBox">
      <div class="valueLabel">Current</div>
      <div class="valueNumber"><span id="currentValue">0.00</span> A</div>
    </div>

    <div class="valueBox">
      <div class="valueLabel">Power</div>
      <div class="valueNumber"><span id="powerValue">0.00</span> W</div>
    </div>

    <div class="valueBox">
      <div class="valueLabel">Resistance</div>
      <div class="valueNumber"><span id="resistanceValue">0.00</span> Ohms</div>
    </div>

    <div class="valueBox">
      <div class="valueLabel">Watt Hours</div>
      <div class="valueNumber"><span id="wattHoursValue">0.000</span> Wh</div>
    </div>
  </div>

  <button onclick="resetWattHours()">Reset Watt Hours</button>
  <div id="health" style="margin-top:12px;color:#888;font-size:13px"></div>

  <script>
    var socket;
    var maxPoints = 300;

    function createChart(id, title, color) {
      return new Chart(document.getElementById(id), {
        type: "line",
        data: {
          labels: [],
          datasets: [{
            data: [],
            borderColor: color,
            backgroundColor: color,
            borderWidth: 2,
            pointRadius: 0,
            tension: 0.25
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          animation: false,
          plugins: {
            legend: {
              display: false
            },
            title: {
              display: true,
              text: title,
              color: "#ffffff"
            }
          },
          scales: {
            x: {
              ticks: {
                color: "#aaaaaa"
              }
            },
            y: {
              ticks: {
                color: "#aaaaaa"
              }
            }
          }
        }
      });
    }

    var voltageChart = createChart("voltageChart", "Volts", "#3b82f6");
    var currentChart = createChart("currentChart", "Amps", "#22c55e");
    var powerChart = createChart("powerChart", "Watts", "#f59e0b");
    var wattHoursChart = createChart("wattHoursChart", "Watt Hours", "#a855f7");

    function addPoint(chart, value) {
      chart.data.labels.push("");

      chart.data.datasets[0].data.push(value);

      if (chart.data.labels.length > maxPoints) {
        chart.data.labels.shift();
        chart.data.datasets[0].data.shift();
      }

      chart.update();
    }

    function connectWebSocket() {
      socket = new WebSocket("ws://" + window.location.host + "/ws");

      socket.onmessage = function(event) {
        var data = JSON.parse(event.data);

        document.getElementById("voltageValue").textContent = data.voltage.toFixed(2);
        document.getElementById("currentValue").textContent = data.current.toFixed(2);
        document.getElementById("powerValue").textContent = data.power.toFixed(2);
        document.getElementById("resistanceValue").textContent = data.resistance.toFixed(2);
        document.getElementById("wattHoursValue").textContent = data.wattHours.toFixed(3);

        addPoint(voltageChart, data.voltage);
        addPoint(currentChart, data.current);
        addPoint(powerChart, data.power);
        addPoint(wattHoursChart, data.wattHours);
      };

      socket.onclose = function() {
        setTimeout(connectWebSocket, 2000);
      };
    }

    function resetWattHours() {
      if (socket.readyState === WebSocket.OPEN) {
        socket.send("resetWattHours");
      }
    }

    connectWebSocket();

    // board health (uptime, memory, INA228 temperature) every 10 s
    function fmtUp(s){const d=Math.floor(s/86400),hh=Math.floor(s%86400/3600),m=Math.floor(s%3600/60);return (d?d+'d ':'')+hh+'h '+m+'m';}
    async function refreshHealth() {
      try {
        const d = await (await fetch('/api/power', { cache: 'no-store' })).json();
        if (d.health) document.getElementById('health').textContent = (h => `up ${fmtUp(h.uptime_s)} · RAM free ${(h.heap_free/1024).toFixed(1)} KB (min ${(h.heap_min/1024).toFixed(1)}, largest block ${(h.heap_largest/1024).toFixed(1)})`+(h.cpu_temp_c!=null?` · board ${h.cpu_temp_c.toFixed(1)} \u00b0C`:'')+` · last reset: ${h.reset_reason}`)(d.health);
      } catch (e) {}
    }
    refreshHealth();
    setInterval(refreshHealth, 10000);
  </script>
</body>
</html>
)WEBPAGE";
