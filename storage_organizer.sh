#!/bin/bash

#===========================
# Storage Analyzer + Organizer
#===========================

CONFIG_FILE="config.ini"
CSV_DB="file_db.csv"
LOG_FILE="logs/alerts.log"
ORG_DIR="organized"

#===========================
# Load Config
#===========================
load_config() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        echo "[!] Missing config.ini"
        exit 1
    fi

    STORAGE_THRESHOLD=$(grep '^STORAGE_THRESHOLD' "$CONFIG_FILE" | cut -d '=' -f2 | tr -d ' ')
    HOG_SIZE_MB=$(grep '^HOG_SIZE_MB' "$CONFIG_FILE" | cut -d '=' -f2 | tr -d ' ')
    SCAN_DIR=$(grep '^SCAN_DIR' "$CONFIG_FILE" | cut -d '=' -f2 | tr -d ' ')
    AUTO_ORGANIZE=$(grep '^AUTO_ORGANIZE' "$CONFIG_FILE" | cut -d '=' -f2 | tr -d ' ')
}

#===========================
# Initialize Environment
#===========================
init_env() {
    mkdir -p logs "$ORG_DIR"/{documents,media,archives,others}
    touch "$CSV_DB"
}

#===========================
# Check Disk Usage
#===========================
disk_usage_check() {
    USAGE=$(df "$SCAN_DIR" | tail -1 | awk '{print $5}' | sed 's/%//')
    if (( USAGE > STORAGE_THRESHOLD )); then
        echo "[!] ALERT: Disk usage at ${USAGE}% exceeds threshold of ${STORAGE_THRESHOLD}%" | tee -a "$LOG_FILE"
    fi
}

#===========================
# Identify Space Hogs
#===========================
find_space_hogs() {
    echo "\n[+] Files > ${HOG_SIZE_MB}MB in $SCAN_DIR:" | tee -a "$LOG_FILE"
    find "$SCAN_DIR" -type f -size +${HOG_SIZE_MB}M -exec ls -lh {} \; | awk '{print $9, $5}' | tee -a "$LOG_FILE"
}

#===========================
# Organize Files
#===========================
organize_files() {
    echo "\n[+] Organizing files..."
    find "$SCAN_DIR" -maxdepth 1 -type f | while read -r file; do
        ext="${file##*.}"
        fname="$(basename "$file")"
        size=$(du -h "$file" | cut -f1)
        mod_date=$(date -r "$file" +"%Y-%m-%d")

        case "$ext" in
            pdf|docx|txt)
                category="documents";;
            jpg|jpeg|png|mp4|mp3)
                category="media";;
            zip|tar|gz|rar)
                category="archives";;
            *)
                category="others";;
        esac

        new_path="$ORG_DIR/$category/$fname"
        mv "$file" "$new_path"

        echo "$fname,$size,$new_path,$ext,$mod_date,$(date +%Y-%m-%d)" >> "$CSV_DB"
    done
}

#===========================
# Dry-Run Preview
#===========================
dry_run_preview() {
    echo "\n[DRY RUN] Previewing organization actions:"
    find "$SCAN_DIR" -maxdepth 1 -type f | while read -r file; do
        ext="${file##*.}"
        fname="$(basename "$file")"

        case "$ext" in
            pdf|docx|txt)
                category="documents";;
            jpg|jpeg|png|mp4|mp3)
                category="media";;
            zip|tar|gz|rar)
                category="archives";;
            *)
                category="others";;
        esac

        echo "Would move: $fname -> $ORG_DIR/$category/"
    done
}

#===========================
# Main Execution
#===========================
main() {
    load_config
    init_env
    disk_usage_check
    find_space_hogs

    if [[ "$AUTO_ORGANIZE" == "yes" ]]; then
        organize_files
    else
        dry_run_preview
    fi
}

main
