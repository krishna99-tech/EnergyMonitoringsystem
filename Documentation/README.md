# ELFORGE Energy Monitoring System — Application Documentation

Complete guide to how the **ELFORGE Energy Monitoring System** (`app.py`) works, how to start and access it, and how to configure devices and network ports.

---

## 1. How the Application Works

The system is a **Flask + SQLite** industrial energy monitoring backend with a real-time **UDP telemetry listener** and **Server-Sent Events (SSE)** live streaming.

```text
┌───────────────────────────┐       UDP JSON (Port 50004)       ┌──────────────────────────────────┐
│  ESP32 Modbus RTU Client  │ ────────────────────────────────► │  app.py (start_udp_listener)     │
│  (or simulate_sensors.py) │   • Telemetry (V, I, PF, Hz, kWh) │  • Parses flat / nested payloads │
└───────────────────────────┘   • Heartbeat (every 10s)         │  • Tracks live heartbeats        │
                                                                │  • Tags Shift (A / B / C)        │
                                                                │  • Inserts into energy.db        │
                                                                └────────────────┬─────────────────┘
                                                                                 │
                                                                                 ▼
┌───────────────────────────┐       HTTP + SSE (Port 5001)      ┌──────────────────────────────────┐
│  Web Browser Dashboard    │ ◄──────────────────────────────── │  Flask Web Server & REST APIs    │
│  (/, /dashboard, /trends, │   • Live updates via /api/stream  │  • Reads devices.json & energy.db│
│   /gauges, /reports)      │   • Analytics & Excel/CSV export  │  • Shift & Production Day logic  │
└───────────────────────────┘                                   └──────────────────────────────────┘
```

### Key Backend Mechanisms (`app.py`)
1. **Database Initialization (`init_db`)**:
   - Uses SQLite (`energy.db`) with table `energy_data`.
   - Automatically creates the table and runs `ensure_columns()` on startup to migrate any missing columns (`slave_id`, `ry`, `yb`, `br`, `device_ip`).
2. **UDP Telemetry & Heartbeat Listener (`start_udp_listener` & `parse_and_insert`)**:
   - Runs in a background daemon thread listening on `0.0.0.0:50004`.
   - **Telemetry Packets**: Supports both **flat** payloads (`{"slave_id": 1, "energy": ...}`) and **nested** payloads (`{"slave1": {...}, "slave2": {...}}`, up to `slave4`).
   - **Heartbeat Packets**: Packets with `"type": "heartbeat"` update the in-memory `DEVICE_HEARTBEATS` dictionary with `last_seen`, `rssi`, `uptime_sec`, `modbus_ok`, and `seq` without writing redundant rows to SQLite.
3. **Online / Offline Device Health (`get_device_health`)**:
   - A device is marked **`ONLINE`** if a UDP heartbeat was received within the last **35 seconds** (or a telemetry row was inserted into `energy.db` within the last **45 seconds**). Otherwise, it is marked **`OFFLINE`**.
4. **Industrial Shifts & Production Day**:
   - **Shift A**: `06:30` – `14:30`
   - **Shift B**: `14:30` – `22:30`
   - **Shift C**: `22:30` – `06:30`
   - **Production Day**: Runs from `06:30:00` of the selected start date to `06:30:00` of the next day (`get_production_bounds` / `get_current_production_date`).
5. **Live Streaming (`/api/stream`)**:
   - Uses Server-Sent Events (`text/event-stream`), polling `energy_data` every 1 second and pushing new readings to connected browsers in real time.

---

## 2. How to Start the Application

### Prerequisites
- **Python 3.6+** (required for f-strings)
- Dependencies listed in `requirements.txt`:
  - `Flask`
  - `openpyxl`

Install dependencies:
```bash
pip install -r requirements.txt
```

### Starting & Stopping on Windows
- **Headless Background Mode (Recommended)**:
  - **Start**: Double-click or run `start.bat` from the project root. It starts `app.py` in the background with no visible terminal window and writes logs to `logs/app.log` and `logs/app_err.log`.
  - **Stop**: Double-click or run `stop.bat` to cleanly terminate the background `app.py` process.
- **Interactive Terminal Mode**:
  ```powershell
  python app.py
  ```

### Starting on Linux / Ubuntu
On Ubuntu/Debian, `python` may point to Python 2.7. Always use `python3` (or a Python 3 virtual environment):
```bash
python3 app.py
```

### Optional: Running the Sensor Simulator
To test the dashboard locally without physical ESP32/MFM384 hardware, run `simulate_sensors.py` in a second terminal:
```bash
python simulate_sensors.py
```

---

## 3. How to Access the Application

Once `app.py` is running, it binds to `0.0.0.0` on port `5001`:
- **Local Machine**: `http://127.0.0.1:5001`
- **Local Network (LAN)**: `http://<SERVER_IP>:5001`

### Web Pages
| Route | Page | Description |
| :--- | :--- | :--- |
| `/` or `/devices` | Home / Devices | Overview of all configured machines, online/offline status, RSSI, and latest KPIs |
| `/dashboard` | Dashboard | Live telemetry table, shift-wise consumption cards, distribution bar chart, and 24h timeline |
| `/gauges` | Analog Gauges | Real-time radial dials for kWh, Power Factor (`0`–`1.50`), Frequency, Voltages, and Currents |
| `/trends` | Trend Charts | Downsampled, smoothed multi-parameter historical waveforms |
| `/reports` | Reports | Shift-wise analytics, daily breakdown table, and Excel (`.xlsx`) export |
| `/alerts` | Alerts | Alerts view |
| `/settings` | Settings | Settings view |

> **Tip:** Append `?ip=<SLAVE_ID>` (e.g., `/dashboard?ip=1`) to filter any page to a specific machine.

### Key API Endpoints
| Endpoint | Method | Description |
| :--- | :--- | :--- |
| `/api/devices` | `GET` | Lists all devices from `devices.json` with live health and latest readings |
| `/api/device/status/<device_id>` | `GET` | Returns online/offline status, RSSI, uptime, and Modbus health for one device |
| `/api/data` | `GET` | Latest single reading (supports `?ip=` and `?slave=`) |
| `/api/raw` | `GET` | Filtered raw records (`?shift=`, `?start_date=`, `?end_date=`, `?ip=`, `?limit=`) |
| `/api/stream` | `GET` | SSE live telemetry stream |
| `/api/energy/shifts` | `GET`, `POST` | Shift-wise energy totals, daily breakdown, and timeline points |
| `/api/trend/<trend_type>` | `POST` | Historical series for `voltage`, `current`, or `power` |
| `/api/raw/export` | `GET` | Downloads filtered raw data as CSV (`energy_data.csv`) |
| `/api/export/excel` | `POST` | Downloads filtered data as an Excel workbook (`energy_report.xlsx`) |

---

## 4. Updating `devices.json`

The file `devices.json` in the project root maps each meter's **Slave ID / Device IP identifier** to its human-readable **Machine Name**:

```json
{
  "1": "Yellow Line",
  "2": "Blue Line",
  "3": "Red Line"
}
```

### How to Add or Rename Devices
1. Open `devices.json` in any text editor.
2. Add or edit key-value pairs where:
   - **Key** (string): The `slave_id` (or `device_ip`) sent by the ESP32 firmware (e.g., `"1"`, `"2"`).
   - **Value** (string): The display name shown in the UI, dropdowns, and exported reports (e.g., `"Yellow Line"`).
3. Save `devices.json` (ensure valid JSON syntax with no trailing comma on the last entry).
4. **No code changes or server restart are required** for `/api/devices` and exports—refresh the browser to see the updated device list.

---

## 5. Updating Ports (`webport` and `UDP_PORT`)

Ports are defined at the top of `app.py` under `# ================= APP CONFIG =================`:

```python
DB_PATH = "energy.db"
UDP_PORT = 50004
webport = 5001
UDP_DEBUG = True
```

### Changing the Web Server Port (`webport`)
1. Update `webport = 5001` in `app.py` to your desired port (e.g., `5002` or `8080`).
2. Restart `app.py`.
3. Access the UI at `http://<SERVER_IP>:<new_webport>`.

### Changing the UDP Telemetry Port (`UDP_PORT`)
If you change `UDP_PORT` in `app.py`, you **must update it in all senders** so packets still reach the server:
1. `app.py` → `UDP_PORT`
2. `firmware/main/main.ino` → `const uint16_t UDP_PORT = ...;` (and re-flash ESP32)
3. `firmware/testingcodes/master_dual_meter/master_dual_meter.ino` → `const uint16_t UDP_PORT = ...;`
4. `simulate_sensors.py` → `UDP_PORT = ...`
5. Restart `app.py`.

> **Firewall Note:** Make sure both `webport` (**TCP**) and `UDP_PORT` (**UDP**) are allowed through Windows Defender Firewall or `ufw` on Linux when accessing from other devices on the network.
