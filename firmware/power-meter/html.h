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

const char index_html[] PROGMEM = R"WEBPAGE(<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Power meter</title>
<script src="/chart.umd.js"></script>
<style>
body{font-family:system-ui,sans-serif;background:#111;color:#eee;margin:0;padding:16px;max-width:1100px}
h1{font-size:1.2em;margin:0 0 12px}
.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(170px,1fr));gap:10px;margin-bottom:12px}
.c{background:#222;border-radius:8px;padding:10px}
.c small{display:block;color:#9ab}
.c b{font-size:1.5em;font-weight:600}
.charts{display:grid;grid-template-columns:repeat(2,1fr);gap:10px;margin-bottom:12px}
.chart{background:#222;border-radius:8px;padding:10px;height:240px}
@media(max-width:700px){.charts{grid-template-columns:1fr}}
button{background:#333;color:#eee;border:1px solid #555;border-radius:4px;padding:6px 10px;font-size:1em;cursor:pointer}
button.off{background:#7f1d1d;border-color:#b91c1c}
#s{color:#777;font-size:.8em;margin-top:12px}
</style></head><body>
<h1>Power meter</h1>
<div class="g">
 <div class="c"><small>Volts</small><b><span id="voltageValue">--</span> V</b></div>
 <div class="c"><small>Amps</small><b><span id="currentValue">--</span> A</b></div>
 <div class="c"><small>Watts</small><b><span id="powerValue">--</span> W</b></div>
 <div class="c"><small>Load resistance</small><b><span id="resistanceValue">--</span> &Omega;</b></div>
 <div class="c"><small>Energy</small><b><span id="wattHoursValue">--</span> Wh</b></div>
</div>
<div class="charts">
 <div class="chart"><canvas id="voltageChart"></canvas></div>
 <div class="chart"><canvas id="currentChart"></canvas></div>
 <div class="chart"><canvas id="powerChart"></canvas></div>
 <div class="chart"><canvas id="wattHoursChart"></canvas></div>
</div>
<button class="off" onclick="resetWattHours()">Reset energy (Wh)</button>
<div id="s"></div>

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
              color: "#9ab"
            }
          },
          scales: {
            x: {
              ticks: { display: false },
              grid: { color: "#333" }
            },
            y: {
              ticks: { color: "#777" },
              grid: { color: "#333" }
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

      socket.onopen = function() { refreshHealth(); };

      socket.onclose = function() {
        document.getElementById('s').textContent = 'connection lost, retrying\u2026';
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
        if (d.health) document.getElementById('s').textContent = (h => `up ${fmtUp(h.uptime_s)} · RAM free ${(h.heap_free/1024).toFixed(1)} KB (min ${(h.heap_min/1024).toFixed(1)}, largest block ${(h.heap_largest/1024).toFixed(1)})`+(h.cpu_temp_c!=null?` · board ${h.cpu_temp_c.toFixed(1)} \u00b0C`:'')+` · last reset: ${h.reset_reason}`)(d.health);
      } catch (e) {}
    }
    refreshHealth();
    setInterval(refreshHealth, 10000);
  </script>
</body>
</html>
)WEBPAGE";
