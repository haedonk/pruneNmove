#!/bin/bash

mkdir -p logs

LOG_FILE="logs/sync-$(date +%Y-%m-%d).log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "FILE MOVER STARTED-------------------"

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <folders_file> <exclude_file>"
    exit 1
fi


FOLDERS_FILE="$1"
EXCLUDE_FILE="$2"

i=0
declare -a toFolders
declare -a fromFolders

while IFS= read -r line || [ -n "$line" ]; do
    if (( i % 2 == 0 )); then
        fromFolders+=("$line")
    else
        toFolders+=("$line")
    fi
    (( i++ ))
done < "$FOLDERS_FILE"

for idx in "${!fromFolders[@]}"; do
    rsync -av --inplace --no-perms --no-owner --no-group --no-times --update \
        --exclude-from="$EXCLUDE_FILE" \
        "${fromFolders[$idx]}" "${toFolders[$idx]}"
done