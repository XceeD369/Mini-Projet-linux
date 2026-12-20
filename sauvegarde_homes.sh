#!/bin/bash
set -euo pipefail
# Dossier de sauvegarde et journal
dossier_backup="/var/backups/etudiants"
log="/var/log/sauvegarde_homes.log"
date_heure=$(date '+%Y%m%d_%H%M%S')
archive="$dossier_backup/sauvegarde_$date_heure.tar.gz"
# Verification root
if [[ "$EUID" -ne 0 ]]; then
    echo "Erreur : lancez le script avec sudo."
    exit 1
fi
# Creer le dossier de sauvegarde et le fichier log s'ils n'existent pas
mkdir -p "$dossier_backup"
chmod 700 "$dossier_backup"
touch "$log"

echo "$(date '+%F %T') Debut de la sauvegarde : $archive" >> "$log"
# Archiver /home et /srv/groupes en gardant les droits (-p)
if tar -czpf "$archive" /home /srv/groupes 2>> "$log"; then
    chmod 600 "$archive"
    echo "$(date '+%F %T') OK : archive creee ($archive)" >> "$log"
else
    echo "$(date '+%F %T') ERREUR : echec de la sauvegarde" >> "$log"
    exit 2
fi
# Rotation: garder uniquement les 7 dernieres archives
# shellcheck disable=SC2012
ls -1t "$dossier_backup"/sauvegarde_*.tar.gz | tail -n +8 | xargs -r rm -f
echo "$(date '+%F %T') Rotation terminee (7 archives max)" >> "$log"
