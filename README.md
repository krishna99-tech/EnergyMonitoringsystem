# ELFORGE Energy Monitoring System

An industrial 3-phase energy monitoring platform for real-time telemetry collection, shift-wise consumption tracking, interactive analytics, and Excel/CSV reporting across **Selec MFM384** energy meters.

---

## Project Structure & Documentation

If you need detailed setup, operational, or hardware instructions, please refer to the dedicated READMEs inside each folder:

| Folder | Purpose | Documentation |
| :--- | :--- | :--- |
| **`Documentation/`** | Application architecture, startup steps, web access, `devices.json`, and port configuration | [Documentation/README.md](Documentation/README.md) |
| **`firmware/`** | ESP32 Modbus RTU firmware, RS485 wiring, MFM384 register map, and slave simulators | [firmware/README.md](firmware/README.md) |
| **`templates/`** | Web dashboard HTML pages (`devices`, `dashboard`, `gauges`, `trends`, `reports`, `alerts`, `settings`) | — |
| **`static/`** | Frontend stylesheets, JavaScript helpers, fonts, and brand images | — |
| **`logs/`** | Runtime output and error logs (`app.log`, `app_err.log`) created by `start.bat` | — |

### Root Files
- `app.py` — Main Flask web server and UDP telemetry receiver
- `devices.json` — Machine/slave ID to display-name mapping
- `energy.db` — SQLite telemetry database
- `requirements.txt` — Python dependencies
- `start.bat` — Windows headless background launcher (logs to `logs/app.log` & `logs/app_err.log`)
- `stop.bat` — Stops the headless background application
- `simulate_sensors.py` — Software sensor simulator for local testing

---

## System Overview

1. **Data Collection**: ESP32 nodes read electrical parameters (Voltage, Current, Power Factor, Frequency, and Cumulative kWh) from MFM384 meters over RS485 and transmit them over Wi-Fi (UDP) along with periodic keepalive heartbeats.
2. **Shift & Production Day Tracking**: Readings are automatically grouped into industrial production days (**06:30 AM to 06:30 AM next day**) and attributed to three shifts:
   - **Shift A (Morning)**: `06:30 AM – 02:30 PM`
   - **Shift B (Evening)**: `02:30 PM – 10:30 PM`
   - **Shift C (Night)**: `10:30 PM – 06:30 AM`
3. **Energy Calculation**: Consumption is calculated from the cumulative meter readings by summing positive interval increases across consecutive records, ignoring resets or anomalous jumps.

---

## Application Views

- **Home / Devices (`/`, `/devices`)**: Live machine cards showing online/offline status, signal strength, and latest electrical readings.
- **Dashboard (`/dashboard`)**: Shift-wise consumption KPIs, distribution bar chart, 24-hour production timeline, and live/filtered data table.
- **Analog Gauges (`/gauges`)**: Real-time radial dials for energy, power factor, frequency, phase voltages, and phase currents.
- **Trend Charts (`/trends`)**: Smoothed multi-parameter historical waveforms across customizable date ranges and shifts.
- **Reports (`/reports`)**: Shift-level analytics, daily breakdown tables, and downloadable Excel (`.xlsx`) reports.

---

_For full instructions on starting the server, accessing the web UI, updating `devices.json`, or changing ports, see [Documentation/README.md](Documentation/README.md)._
_For ESP32 hardware wiring and flashing instructions, see [firmware/README.md](firmware/README.md)._
