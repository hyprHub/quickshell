#!/bin/bash
# protect-eyes.sh - Eye protection for Hyprland
# Locks keyboard/mouse after 2h30m work time (3min break)
# Auto-locks after 5min idle using hyprlock

set -e

# Paths
LOCK_CMD="hyprctl dispatch lock"
IDLE_LOCK_MINUTES=5
WORK_LIMIT_MINUTES=150  # 2h30m
BREAK_DURATION_MINUTES=3

# State file to track work time
STATE_DIR="$HOME/.cache/protect-eyes"
WORK_START_FILE="$STATE_DIR/last_work_start"
BREAK_FILE="$STATE_DIR/break_active"
IDLE_FILE="$STATE_DIR/idle_locked"

mkdir -p "$STATE_DIR"

# Get idle time in minutes
get_idle_minutes() {
    local idle_ms
    idle_ms=$(xprintidle 2>/dev/null || echo 0)
    echo $((idle_ms / 60000))
}

# Get current timestamp in seconds
now() {
    date +%s
}

# Lock screen
lock_screen() {
    $LOCK_CMD 2>/dev/null || hyprlock &
}

# Check if we should start a break (after 2h30m work)
check_work_time() {
    local work_start=0
    local idle_min=0

    if [[ -f "$WORK_START_FILE" ]]; then
        work_start=$(cat "$WORK_START_FILE")
    else
        # First run - record start time
        now > "$WORK_START_FILE"
        return 0
    fi

    local elapsed_min=$(( ($(now) - work_start) / 60 ))

    if [[ $elapsed_min -ge $WORK_LIMIT_MINUTES ]]; then
        echo "[BREAK NEEDED] Worked $elapsed_min minutes - starting $BREAK_DURATION_MINUTES min break"
        echo "1" > "$BREAK_FILE"
        lock_screen

        # Set break end time
        local break_end=$(($(now) + BREAK_DURATION_MINUTES * 60))
        echo "$break_end" > "$STATE_DIR/break_end"

        # Wait for break to finish
        while [[ $(now) -lt $break_end ]]; do
            remaining=$((break_end - $(now)))
            mins=$(((remaining + 59) / 60))
            echo "[BREAK] ${mins}m remaining..."
            sleep 10

            # Check if user is active (less than 1 minute idle)
            idle_min=$(get_idle_minutes)
            if [[ $idle_min -lt 1 ]]; then
                echo "User is active during break"
            fi
        done

        echo "[BREAK OVER] Resuming work timer"
        rm -f "$BREAK_FILE"
        rm -f "$STATE_DIR/break_end"
        now > "$WORK_START_FILE"
        return 1
    fi

    echo "[WORK ${elapsed_min}/${WORK_LIMIT_MINUTES}m]"
    return 0
}

# Check idle lock (5 minutes idle)
check_idle_lock() {
    local idle_min
    idle_min=$(get_idle_minutes)

    if [[ $idle_min -ge $IDLE_LOCK_MINUTES ]]; then
        echo "[IDLE ${idle_min}m] Auto-locking..."
        echo "1" > "$IDLE_FILE"
        lock_screen

        # Wait for user to become active again
        while true; do
            idle_min=$(get_idle_minutes)
            if [[ $idle_min -lt 1 ]]; then
                echo "[IDLE] User active again"
                rm -f "$IDLE_FILE"
                break
            fi
            sleep 5
        done
    else
        echo "[IDLE ${idle_min}m] OK"
    fi
}

# Format work time as h:mm
WORK_HOURS=$((WORK_LIMIT_MINUTES / 60))
WORK_MINS=$((WORK_LIMIT_MINUTES % 60))

echo "=== Eye Protection Started ==="
echo "Work limit: ${WORK_LIMIT_MINUTES}m (${WORK_HOURS}h${WORK_MINS}m)"
echo "Break duration: ${BREAK_DURATION_MINUTES}m"
echo "Idle lock: ${IDLE_LOCK_MINUTES}m"
echo "=============================="

while true; do
    # Check break status
    if [[ -f "$BREAK_FILE" ]]; then
        echo "[BREAK IN PROGRESS] Waiting for break to end..."
        sleep 10
        continue
    fi

    # Check idle lock
    check_idle_lock

    # Check work time limit
    check_work_time

    sleep 30  # Check every 30 seconds
done
