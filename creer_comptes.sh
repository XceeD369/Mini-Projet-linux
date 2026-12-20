#!/bin/bash
set -euo pipefail
# Fichiers de sortie
log="/var/log/creer_comptes.log"
pass="/root/identifiants.csv"
# Compteurs
crees=0
ignores=0
erreurs=0
# Mode simulation(-n)
simulation=0
if [[ "${1:-}" == "-n" ]]; then
    simulation=1
    shift
fi
# Verification root(code 1)
if [[ "$EUID" -ne 0 && "$simulation" -eq 0 ]]; then
    echo "Erreur : lancez le script avec sudo."
    exit 1
fi
# Verification du fichier CSV(code 2)
csv="${1:-}"
if [[ -z "$csv" || ! -f "$csv" ]]; then
    echo "Usage : $0 [-n] fichier.csv"
    exit 2
fi
# Creation des fichiers si on n'est pas en simulation
if [[ "$simulation" -eq 0 ]]; then
    touch "$log"
    touch "$pass"
    chmod 600 "$pass"
    echo "login;mot_de_passe" > "$pass"
fi
# Lecture du CSV ligne par ligne
premiere_ligne=1
while IFS=';' read -r login nom prenom groupe || [[ -n "$login" ]]; do
    # Ignorer l'en-tete
    if [[ "$premiere_ligne" -eq 1 ]]; then
        premiere_ligne=0
        continue
    fi
    # Nettoyage des retours chariot Windows(\r)
    login="${login%$'\r'}"
    nom="${nom%$'\r'}"
    prenom="${prenom%$'\r'}"
    groupe="${groupe%$'\r'}"
    # Ignorer les lignes vides
    if [[ -z "$login" ]]; then
        continue
    fi
    # Verification des champs manquants
    if [[ -z "$nom" || -z "$prenom" || -z "$groupe" ]]; then
        echo "$(date '+%F %T') ERREUR : ligne incomplete ($login)" | tee -a "$log"
        erreurs=$((erreurs + 1))
        continue
    fi
    # Creer le groupe s'il n'existe pas
    if ! getent group "$groupe" >/dev/null; then
        if [[ "$simulation" -eq 1 ]]; then
            echo "[SIMULATION] groupadd $groupe"
        else
            groupadd "$groupe"
            echo "$(date '+%F %T') Groupe cree : $groupe" >> "$log"
        fi
    fi
    # Partie B: repertoire partage du groupe avec SGID (2770)
    dossier="/srv/groupes/$groupe"
    if [[ ! -d "$dossier" ]]; then
        if [[ "$simulation" -eq 1 ]]; then
            echo "[SIMULATION] creation dossier $dossier (2770)"
        else
            mkdir -p "$dossier"
            chown "root:$groupe" "$dossier"
            chmod 2770 "$dossier"
            echo "$(date '+%F %T') Dossier cree : $dossier" >> "$log"
        fi
    fi
    # Si le compte existe deja, on l'ignore
    if id "$login" &>/dev/null; then
        if [[ "$simulation" -eq 1 ]]; then
            echo "[SIMULATION] IGNORE : $login existe deja"
        else
            echo "$(date '+%F %T') IGNORE : $login existe deja" >> "$log"
        fi
        ignores=$((ignores + 1))
        continue
    fi
    # Generation du mot de passe aleatoire
    mdp=$(openssl rand -base64 12)

    if [[ "$simulation" -eq 1 ]]; then
        echo "[SIMULATION] creation compte $login ($prenom $nom) groupe $groupe"
        crees=$((crees + 1))
    else
        if useradd -m -s /bin/bash -c "$prenom $nom" -g "$groupe" "$login"; then
            echo "$login:$mdp" | chpasswd
            chage -d 0 "$login"
            chmod 700 "/home/$login"
            echo "$login;$mdp" >> "$pass"
            echo "$(date '+%F %T') CREE : $login ($groupe)" >> "$log"
            crees=$((crees + 1))
        else
            echo "$(date '+%F %T') ERREUR : impossible de creer $login" | tee -a "$log"
            erreurs=$((erreurs + 1))
        fi
    fi
done < "$csv"
# Bilan final
echo "----- Bilan -----"
echo "Crees   : $crees"
echo "Ignores : $ignores"
echo "Erreurs : $erreurs"
