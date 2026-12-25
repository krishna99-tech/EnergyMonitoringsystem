# ELFORGE Energy Monitoring System — ESP32 Firmware

This directory contains the ESP32 Modbus RTU firmware, bench-testing simulators, and meter documentation for the **ELFORGE Energy Monitoring System**.

The firmware polls **Selec MFM384 / MFM383A-C** 3-phase multifunction energy meters over **RS485 (Modbus RTU)** and transmits telemetry and keepalive heartbeats over **Wi-Fi (UDP)** to the Flask backend (`app.py`).

---

## Directory Structure

```text
firmware/
├── main/
│   └── main.ino                              # Production ESP32 Modbus RTU Master firmware
├── selec/
│   └── MFM383A-C_Instruction-Manual.pdf      # Selec meter reference manual
└── testingcodes/
    ├── master_dual_meter/
    │   └── master_dual_meter.ino             # Bench-test Master sketch (struct-based, 300ms poll)
    ├── slave1_fixed/
    │   └── slave1_fixed.ino                  # ESP32 MFM384 Slave 1 simulator (RS485)
    └── slave2_fixed/
        └── slave2_fixed.ino                  # ESP32 MFM384 Slave 2 simulator (RS485)
```

---

## Hardware & Wiring (ESP32 ↔ RS485 ↔ MFM384)

All sketches use `Serial2` on the ESP32 with an external RS485 transceiver (e.g., MAX485 / SP3485):

| ESP32 GPIO | Function | RS485 Transceiver Pin |
| :--- | :--- | :--- |
| `GPIO 32` | `RXD2` (UART2 RX) | `RO` (Receiver Output) |
| `GPIO 33` | `TXD2` (UART2 TX) | `DI` (Driver Input) |
| `GPIO 4` | `DE_RE` (Direction Control) | `DE` + `RE` (tied together) |

- **Serial Settings**: `9600` baud, `8N1` (`SERIAL_8N1`)
- **Default Slave ID**: `1`

---

## MFM384 Modbus Register Map

The firmware reads **12 Input Register pairs** (`readIreg`, 2 consecutive 16-bit registers per parameter) decoded as 32-bit IEEE 754 floats in **DCBA** byte order:

| Parameter | Description | Register Address | Unit |
| :--- | :--- | :--- | :--- |
| `REG_VR` | Phase R to Neutral Voltage | `0` | V |
| `REG_VY` | Phase Y to Neutral Voltage | `2` | V |
| `REG_VB` | Phase B to Neutral Voltage | `4` | V |
| `REG_RY` | Line R-Y Voltage | `8` | V |
| `REG_YB` | Line Y-B Voltage | `10` | V |
| `REG_BR` | Line B-R Voltage | `12` | V |
| `REG_IR` | Phase R Current | `16` | A |
| `REG_IY` | Phase Y Current | `18` | A |
| `REG_IB` | Phase B Current | `20` | A |
| `REG_PF` | Power Factor | `54` | — |
| `REG_FREQ` | Grid Frequency | `56` | Hz |
| `REG_ENERGY` | Total Active Energy | `96` | kWh |

> **Note:** Each register pair is polled sequentially (`MODBUS_POLL_INTERVAL`: `500 ms` in `main.ino`, `300 ms` in `master_dual_meter.ino`).

---

## UDP Communication Protocol

Data is sent as JSON over **UDP port `50004`** (matching `UDP_PORT = 50004` in `app.py`).

### 1. Telemetry Packet (`sendData`)
Sent once on startup after the first complete Modbus cycle, and then every **5 minutes** (`TELEMETRY_INTERVAL_MS = 300000UL`):

```json
{
  "slave_id": 1,
  "energy": 1050.25,
  "power_factor": 0.980,
  "frequency": 50.01,
  "vr": 230.10,
  "vy": 229.80,
  "vb": 230.40,
  "ry": 398.50,
  "yb": 399.10,
  "br": 398.90,
  "ir": 15.20,
  "iy": 14.95,
  "ib": 15.10
}
```

### 2. Heartbeat Keepalive Packet (`sendHeartbeat`)
Sent every **10 seconds** (`HEARTBEAT_INTERVAL = 10000`) to keep the dashboard device status `ONLINE` and report Wi-Fi signal strength and Modbus bus health (reset whenever telemetry is sent):

```json
{
  "type": "heartbeat",
  "slave_id": 1,
  "seq": 42,
  "uptime_sec": 420,
  "rssi": -62,
  "modbus_ok": true
}
```

---

## Required Libraries & Setup

Install the following in **Arduino IDE** (or PlatformIO) with the **ESP32** board package:

1. `WiFi.h` & `WiFiUdp.h` (included with ESP32 Arduino core)
2. `ModbusRTU.h` (from the **modbus-esp8266** library by Andre Sarmento Barbosa / emelianov)

### Network Configuration Before Flashing

Update the network constants at the top of [`main/main.ino`](main/main.ino) to match your site network and backend server:

- `WIFI_SSID` / `WIFI_PASS`
- `localIP`, `gateway`, `subnet`, `dns`
- `SERVER_IP` (IP address of the machine running `app.py`)
- `UDP_PORT` (`50004` by default)
- `SLAVE_ID` (unique meter ID, e.g., `1`, `2`, etc.)

---

## Bench Testing with Slave Simulators

If physical MFM384 meters are unavailable, you can simulate meters on an RS485 bus using a second ESP32:

1. Flash [`testingcodes/slave1_fixed/slave1_fixed.ino`](testingcodes/slave1_fixed/slave1_fixed.ino) (Slave ID `1`) or [`testingcodes/slave2_fixed/slave2_fixed.ino`](testingcodes/slave2_fixed/slave2_fixed.ino) (Slave ID `2`) onto a test ESP32.
   - These simulators declare only the sparse MFM384 register pairs (`mb.addIreg(reg, 2)`), encode values in DCBA float format, and refresh simulated readings every `2000 ms`.
2. Connect `A` ↔ `A`, `B` ↔ `B`, and `GND` ↔ `GND` between the Master and Slave RS485 transceivers.
3. Flash [`main/main.ino`](main/main.ino) (or [`testingcodes/master_dual_meter/master_dual_meter.ino`](testingcodes/master_dual_meter/master_dual_meter.ino)) onto the Master ESP32 and monitor the Serial Monitor at `115200` baud.
