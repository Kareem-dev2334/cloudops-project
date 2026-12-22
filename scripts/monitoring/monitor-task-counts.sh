#!/bin/bash

if [ "$#" -ne 0 ]; then
    echo "Usage: $0 < SAMPLES_FILE" >&2
    exit 2
fi

consecutive=0
alert_active=0

while read -r desired running extra || [ -n "$desired$running$extra" ]; do
    if [[ ! "$desired" =~ ^(0|[1-9][0-9]{0,9})$ ]] ||
       [[ ! "$running" =~ ^(0|[1-9][0-9]{0,9})$ ]] ||
       [ -n "$extra" ]; then
        state=missing
    elif [ "$desired" -eq 0 ]; then
        state=paused
    elif [ "$running" -lt "$desired" ]; then
        state=shortfall
    else
        state=healthy
    fi

    case "$state" in
        shortfall)
            consecutive=$((consecutive + 1))
            if [ "$consecutive" -ge 2 ] && [ "$alert_active" -eq 0 ]; then
                echo "ALERT: two consecutive task shortfalls"
                alert_active=1
            fi
            ;;
        missing)
            consecutive=0
            ;;
        healthy)
            consecutive=0
            if [ "$alert_active" -eq 1 ]; then
                echo "RECOVERED: running count meets desired count"
                alert_active=0
            fi
            ;;
        paused)
            consecutive=0
            alert_active=0
            ;;
    esac

    echo "Desired=$desired Running=$running State=$state Consecutive=$consecutive Alert=$alert_active"
done
