#!/bin/bash

set -euo pipefail

rep_archives="/var/backups/archives_depart"
log="/var/log/supprimer_comptes.log"
csv="${1:-}"
# Verification root
if [[ "$EUID" -ne 0 ]]; then
    echo "Erreur : lancez ce script avec sudo." >&2
    exit 1
fi
# Verification de l'argument CSV
if [[ -z "$csv" || ! -f "$csv" ]]; then
    echo "Usage : sudo $0 <fichier.csv>" >&2
    exit 2
fi

mkdir -p "$rep_archives"
chmod 700 "$rep_archives"
touch "$log"

ligne=0
while IFS=';' read -r login _ || [[ -n "$login" ]]; do
    ligne=$((ligne + 1))
    [[ "$ligne" -eq 1 ]] && continue

    login="${login%$'\r'}"
    [[ -z "$login" ]] && continue

    # Ignorer si le compte n'existe pas
    if ! id "$login" &>/dev/null; then
        echo "$(date '+%F %T') IGNORE : $login inexistant" | tee -a "$log"
        continue
    fi

    # Archiver le dossier personnel avant suppression
    if [[ -d "/home/$login" ]]; then
        archive="$rep_archives/${login}_$(date '+%Y%m%d_%H%M%S').tar.gz"
        tar -czpf "$archive" "/home/$login" 2>> "$log"
        chmod 600 "$archive"
    fi

    # Supprimer le compte et son /home
    userdel -r "$login" 2>> "$log"
    echo "$(date '+%F %T') SUPPRIME : $login archive puis supprime" | tee -a "$log"
done < "$csv"
