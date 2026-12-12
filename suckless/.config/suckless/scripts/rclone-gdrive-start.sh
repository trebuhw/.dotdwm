#!/usr/bin/env bash

# Montuje/odmontowuje Google Drive przez rclone (toggle).
# Dokumenty Google (Docs/Sheets/Slides) są widoczne jako pliki .url.

set -uo pipefail

REMOTE="gdrive:"
MOUNTPOINT="$HOME/GoogleDrive"
LOGDIR="$HOME/.local/log"
LOGFILE="$LOGDIR/rclone-mount.log"

mkdir -p "$MOUNTPOINT" "$LOGDIR"

log() {
    printf '%s: %s\n' "$(date '+%F %T')" "$*" >> "$LOGFILE"
}

notify() {
    # $1 = pilność (low/normal/critical), $2 = tytuł, $3 = treść
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -u "$1" "$2" "$3" >/dev/null 2>&1 || true
    fi
}

# Wymagane polecenia
if ! command -v rclone >/dev/null 2>&1; then
    log "BŁĄD – nie znaleziono polecenia rclone"
    notify critical "Google Drive – BŁĄD" "Nie znaleziono rclone."
    exit 1
fi

if ! command -v mountpoint >/dev/null 2>&1; then
    log "BŁĄD – nie znaleziono polecenia mountpoint"
    notify critical "Google Drive – BŁĄD" "Nie znaleziono polecenia mountpoint."
    exit 1
fi

FUSERMOUNT=""
if command -v fusermount3 >/dev/null 2>&1; then
    FUSERMOUNT="$(command -v fusermount3)"
elif command -v fusermount >/dev/null 2>&1; then
    FUSERMOUNT="$(command -v fusermount)"
fi

# Jeśli zamontowane – odmontuj.
if mountpoint -q "$MOUNTPOINT"; then
    if [[ -z "$FUSERMOUNT" ]]; then
        log "BŁĄD – nie znaleziono fusermount3 ani fusermount"
        notify critical "Google Drive – BŁĄD" "Nie znaleziono narzędzia do odmontowania."
        exit 1
    fi

    notify normal "Google Drive" "Odmontowuję..."
    log "Rozpoczynam odmontowanie $MOUNTPOINT"

    if "$FUSERMOUNT" -u "$MOUNTPOINT" >> "$LOGFILE" 2>&1; then
        log "Odmontowano pomyślnie"
        notify normal "Google Drive" "Odmontowano pomyślnie."
        exit 0
    fi

    # Jedna ponowna próba – np. gdy chwilowo kończy się operacja na pliku.
    log "Pierwsza próba odmontowania nieudana; ponawiam po 3 sekundach"
    sleep 3

    if "$FUSERMOUNT" -u "$MOUNTPOINT" >> "$LOGFILE" 2>&1; then
        log "Odmontowano pomyślnie przy drugiej próbie"
        notify normal "Google Drive" "Odmontowano pomyślnie."
        exit 0
    fi

    log "BŁĄD – odmontowanie nie powiodło się; możliwe, że pliki lub katalogi są używane"
    notify critical "Google Drive – BŁĄD" "Odmontowanie nie powiodło się. Zamknij pliki używane z Google Drive i spróbuj ponownie."
    exit 1
fi

# Jeśli niezamontowane – montuj.
notify normal "Google Drive" "Rozpoczynam montowanie..."
log "Start montowania $REMOTE -> $MOUNTPOINT"

if ! rclone mount "$REMOTE" "$MOUNTPOINT" \
    --vfs-cache-mode writes \
    --vfs-write-back 10s \
    --vfs-cache-max-age 24h \
    --dir-cache-time 24h \
    --poll-interval 15s \
    --attr-timeout 1s \
    --buffer-size 16M \
    --transfers 4 \
    --checkers 8 \
    --drive-export-formats url \
    --log-file "$LOGFILE" \
    --log-level INFO \
    --daemon \
    --daemon-wait 30s; then
    log "BŁĄD – rclone nie uruchomił montowania"
    notify critical "Google Drive – BŁĄD" "Montowanie nie powiodło się. Sprawdź: $LOGFILE"
    exit 1
fi

# Dodatkowa kontrola punktu montowania po powrocie rclone.
if mountpoint -q "$MOUNTPOINT"; then
    log "Zamontowano pomyślnie: $MOUNTPOINT"
    notify normal "Google Drive" "Zamontowano pomyślnie: $MOUNTPOINT"
    exit 0
fi

log "BŁĄD – rclone zakończył start, ale punkt montowania nie jest aktywny"
notify critical "Google Drive – BŁĄD" "Montowanie nie jest aktywne. Sprawdź: $LOGFILE"
exit 1
