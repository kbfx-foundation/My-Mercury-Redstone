#!/bin/bash

# =============================================================================
# WiFi Signal Strength LED Indicator for Raspberry Pi
# =============================================================================
#
# SETUP – Run automatically on system startup (systemd):
#
# 1. Move the script to a permanent location:
#    sudo mv wifi-leds.sh /usr/local/bin/wifi-leds.sh
#    sudo chmod +x /usr/local/bin/wifi-leds.sh
#
# 2. Create the service file:
#    sudo nano /etc/systemd/system/wifi-leds.service
#
#    Paste the following content:
#
#    [Unit]
#    Description=WiFi Signal Strength LEDs
#    After=network.target
#
#    [Service]
#    Type=simple
#    ExecStart=/usr/local/bin/wifi-leds.sh
#    Restart=always
#    RestartSec=5
#    User=root
#
#    [Install]
#    WantedBy=multi-user.target
#
# 3. Enable and start the service:
#    sudo systemctl daemon-reload
#    sudo systemctl enable wifi-leds.service
#    sudo systemctl start wifi-leds.service
#
# Useful commands:
#    sudo systemctl status wifi-leds
#    sudo systemctl stop wifi-leds
#    sudo systemctl disable wifi-leds
#    journalctl -u wifi-leds -f
#
# =============================================================================

# === Configuration ===
STATUS_LED=17
LED1=27
LED2=22
LED3=23

# Thresholds for 6 levels (dBm) – adjust as needed
T6=-45   # level 6 – all LEDs solid
T5=-55   # level 5 – two solid + third blinking
T4=-65   # level 4 – two solid
T3=-75   # level 3 – one solid + second blinking
T2=-85   # level 2 – first LED solid
T1=-95   # level 1 – first LED blinking

cleanup() {
    pinctrl set $STATUS_LED op dl
    pinctrl set $LED1 op dl
    pinctrl set $LED2 op dl
    pinctrl set $LED3 op dl
    exit 0
}

trap cleanup SIGINT SIGTERM EXIT

# === One-time commands at the start of the script ===
rfkill block bluetooth
pinctrl set 2 op dh

# Turn on status LED and turn off the others
pinctrl set $STATUS_LED op dh
pinctrl set $LED1 op dl
pinctrl set $LED2 op dl
pinctrl set $LED3 op dl

prev_level=-1
blink_on=0

while true; do
    # Read signal strength
    signal=$(iwconfig wlan0 2>/dev/null | grep -o 'Signal level=[-0-9]*' | cut -d= -f2)

    # Determine level 0–6
    level=0
    if [[ -n "$signal" ]]; then
        if   (( signal >= T6 )); then level=6
        elif (( signal >= T5 )); then level=5
        elif (( signal >= T4 )); then level=4
        elif (( signal >= T3 )); then level=3
        elif (( signal >= T2 )); then level=2
        elif (( signal >= T1 )); then level=1
        fi
    fi

    # Update LEDs only when the level changes
    if (( level != prev_level )); then
        # Turn off all signal LEDs
        pinctrl set $LED1 op dl
        pinctrl set $LED2 op dl
        pinctrl set $LED3 op dl

        # Set solid LEDs
        (( level >= 2 )) && pinctrl set $LED1 op dh
        (( level >= 4 )) && pinctrl set $LED2 op dh
        (( level >= 6 )) && pinctrl set $LED3 op dh

        prev_level=$level
        blink_on=0
    fi

    # Handle blinking (levels 1, 3, 5)
    if (( level == 1 || level == 3 || level == 5 )); then
        if   (( level == 1 )); then blink_led=$LED1
        elif (( level == 3 )); then blink_led=$LED2
        else                        blink_led=$LED3
        fi

        if (( blink_on == 0 )); then
            pinctrl set $blink_led op dh
            blink_on=1
        else
            pinctrl set $blink_led op dl
            blink_on=0
        fi
    fi

    sleep 0.333
done
