#!/bin/bash

LOG_FILE="logs/sync-$(date +%Y-%m-%d).log"
exec > >(tee -a "$LOG_FILE") 2>&1

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <source_dir> <prune_file> [--dry-run]"
    exit 1
fi

echo "DIR PRUNING STARTED-------------------"


SOURCE_DIR="$1"
PRUNE_FILE="$2"
DRY_RUN=false
RESULT=0
UNIT=bytes
TOTAL=0
CUTOFF_DAYS=30

if [[ "$*" == *"--dry-run"* ]]; then
    DRY_RUN=true
fi

convert() {
    local bytes="$1"
    if (( bytes < 1024 )); then
        RESULT=$bytes
        UNIT=bytes
    elif (( bytes < 1048576 )); then
        RESULT=$(( bytes / 1024 ))
        UNIT=KiB
    elif (( bytes < 1073741824 )); then
        RESULT=$(( bytes / 1048576 ))
        UNIT=MiB
    else
        RESULT=$(( bytes / 1073741824 ))
        UNIT=GiB
    fi
    (( TOTAL += bytes ))
}

# Build single find expression from prune list
mapfile -t PRUNE_DIRS < <(grep -v '^\s*#' "$PRUNE_FILE" | grep -v '^\s*$')

name_args=()
for dir_name in "${PRUNE_DIRS[@]}"; do
    name_args+=( -o -name "$dir_name" )
done
unset 'name_args[0]'  

echo "Scanning projects older than $CUTOFF_DAYS days in $SOURCE_DIR..."
echo ""

while read -r project; do
    echo "📁 $(basename "$project")"
    project_stamp=$(stat -c %y "$project")

    while read -r target; do
        [ -z "$target" ] && continue
        size=$(du -sb "$target" 2>/dev/null | cut -f1)
        convert "$size"
        if [ "$DRY_RUN" = true ]; then
            echo "  [DRY RUN] Would remove: $target $RESULT $UNIT"
        else
            echo "  Removing: $target $RESULT $UNIT"
            rm -rf "$target"
        fi
    done < <(find "$project" -type d \( "${name_args[@]}" \) -prune)

    touch -d "$project_stamp" "$project"

done < <(find "$SOURCE_DIR" -maxdepth 2 -mindepth 2 -type d -mtime +$CUTOFF_DAYS)

echo ""
while read -r project; do
    f_size=$(du -sb "$project" 2>/dev/null | cut -f1)
    convert "$f_size"
    echo "📁 basename $(basename "$project") $RESULT $UNIT"
done < <(find "$SOURCE_DIR" -maxdepth 1 -mindepth 1 -type d -mtime +$CUTOFF_DAYS)

convert $TOTAL
echo ""
echo "Total freed: $RESULT $UNIT"