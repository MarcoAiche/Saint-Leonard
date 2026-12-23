# Saint Leonard — Dedicated Server Hosting (24/7)

Diese Datei fasst die feste Server-Einrichtung für **Saint Leonard** (`Net.VERSION = "0.9"`, UDP `24680`) zusammen, damit Simon, Marco und künftige Coding-Agents alle Daten und Befehle an einem Ort haben.

## Hardware & System

| Komponente | Wert |
|---|---|
| Gerät | Acer Aspire 5 Laptop |
| CPU | AMD Ryzen 5 5500U (12 Threads) |
| RAM | 14 GiB |
| Speicher | ~87 GiB frei (Ubuntu Server LVM) |
| OS | Ubuntu Server 24.04.5 LTS |
| Engine | Godot **4.7.2** Linux headless (`/usr/local/bin/godot`) |

## Netzwerk & Verbindung

| Zweck | Adresse / Port | Hinweis |
|---|---|---|
| **Tailscale (dauerhaft)** | **`100.71.68.88`** / UDP **`24680`** | Bleibt gleich, auch nach Raum-/LAN-/WLAN-Wechsel (**Key Expiry deaktiviert**) |
| Heimnetz (altes WLAN) | `10.0.0.140` / UDP `24680` | Kann sich beim Umstellen auf LAN-Kabel ändern |
| SSH lokal | `ssh saint-leonard` | `~/.ssh/config` (`10.0.0.140`, User `simon`, Key `~/.ssh/id_ed25519`) |
| SSH via Tailscale | `ssh saint-leonard-ts` | `~/.ssh/config` (`100.71.68.88`, funktioniert von überall) |

### Freunde einladen (Tailscale Share)
1. Im Tailscale-Dashboard (`login.tailscale.com/admin/machines`) bei **`saint-leonard`** auf **`…` → Share** klicken.
2. Einladungslink an Marco & Freunde senden — sie sehen **ausschließlich** den Spielserver (keine anderen Geräte).
3. Im Spiel auf **„Online-Welt beitreten“** klicken und **`100.71.68.88`** eingeben (Port `24680` ist Standard).

## Firewall (`ufw`)

- Standard: **eingehend blockieren (`deny incoming`)**, ausgehend erlauben (`allow outgoing`).
- Erlaubte Regeln:
  - `22/tcp` — SSH
  - `in on tailscale0` — kompletter Zugriff über Tailscale (inkl. `24680/udp`)
  - `24680/udp` aus `10.0.0.0/8` und `192.168.0.0/16` — lokales Heimnetz
- Öffentliches Internet ist komplett geblockt (kein Port-Forwarding im Router nötig).

## 24/7-Laptop-Konfiguration

- **Deckel zu = kein Standby:** `/etc/systemd/logind.conf.d/99-server-lid.conf` (`HandleLidSwitch*=ignore`, `IdleAction=ignore`)
- **Sleep/Hibernate deaktiviert:** `sleep.target`, `suspend.target`, `hibernate.target`, `hybrid-sleep.target` maskiert
- **Konsole/Display:** `consoleblank=60` in GRUB (Bildschirm schaltet sich nach 60 s ab)
- **Strom & Updates:** `tlp` aktiv; `unattended-upgrades` mit `Automatic-Reboot "false"` (`/etc/apt/apt.conf.d/99-no-auto-reboot`)
- **LAN-Automatik (`enp3s0`):** `/etc/netplan/99-lan-dhcp.yaml` (`dhcp4: true`, `optional: true`) — beim Anstecken eines LAN-Kabels in einem anderen Raum holt er sich automatisch eine IP.
- **Locale:** `de_DE.UTF-8` installiert und generiert.

## Dienst & Wichtige Pfade (auf dem Server)

| Was | Pfad |
|---|---|
| `systemd`-Unit | `/etc/systemd/system/saint-leonard-server.service` (`User=simon`, `Restart=always`, `RestartSec=5`) |
| Projektordner | `/home/simon/saint-leonard` |
| Vorgebackene Welt | `/home/simon/saint-leonard/data/world_baked.scn` (+ `.hash`, kopiert für schnelle Restarts) |
| Spielstände & 5 Backups | `/home/simon/.local/share/godot/app_userdata/Saint-Leonard/saves/` |
| Server-Konfiguration | `/home/simon/.local/share/godot/app_userdata/Saint-Leonard/server.cfg` |

## Häufige Befehle

```bash
# Vom Mac aus neues Projekt-Update deployen (wählt automatisch Tailscale oder lokales LAN):
bash ~/Downloads/deploy_saint_leonard.sh
# oder explizit über Tailscale:
bash ~/Downloads/deploy_saint_leonard.sh saint-leonard-ts

# Status & Live-Logs auf dem Server:
ssh saint-leonard-ts "systemctl status saint-leonard-server"
ssh saint-leonard-ts "journalctl -u saint-leonard-server -f"

# Server neu starten:
ssh saint-leonard-ts "sudo systemctl restart saint-leonard-server"

# Offenen UDP-Port prüfen:
ssh saint-leonard-ts "ss -lun | grep 24680"
```

> **Hinweis zu `world_baked.scn`:** Im Headless-Modus blockiert `WorldBuilder` absichtlich das Speichern der `.scn`, damit Dummy-Renderer keine MultiMesh-Transforms nullen. Die gültige Datei vom Mac wird einmalig per `rsync` übertragen (`deploy_saint_leonard.sh` überschreibt sie nicht).
