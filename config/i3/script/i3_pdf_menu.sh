#!/usr/bin/env bash
# Sourced by i3_rofi_omnisearch.sh after its common Rofi and clipboard helpers.

PDF_SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
PDF_SEARCH_HELPER="$PDF_SCRIPT_DIR/i3_pdf_search.py"
PDF_DEFAULT_DIR="$HOME/Documents/PAPERS"
PDF_DEFAULT_LABEL=Papers
if [[ ! -d "$PDF_DEFAULT_DIR" ]]; then
    PDF_DEFAULT_DIR="$HOME/Documents/PDF"
    PDF_DEFAULT_LABEL="PDF folder"
fi
if [[ ! -d "$PDF_DEFAULT_DIR" ]]; then
    PDF_DEFAULT_DIR="$HOME/Documents"
    PDF_DEFAULT_LABEL=Documents
fi
PDF_VIEWER=sioyek
PDF_CACHE_DIR="$CACHE_DIR/pdf"
mkdir -p "$PDF_CACHE_DIR"

pdf_cache_paths() {
    local directory=$1 query=$2 match_mode=$3 max_files=$4
    PDF_KEY=$(printf '%s\0%s\0%s\0%s' "$directory" "$query" "$match_mode" "$max_files" | sha256sum | cut -d' ' -f1)
    PDF_RECORDS="$PDF_CACHE_DIR/$PDF_KEY.jsonl"
    PDF_DISPLAY="$PDF_CACHE_DIR/$PDF_KEY.rows"
    PDF_META="$PDF_CACHE_DIR/$PDF_KEY.meta.json"
    PDF_LIVE_RECORDS="$PDF_CACHE_DIR/$PDF_KEY.live.jsonl"
    PDF_LIVE_DISPLAY="$PDF_CACHE_DIR/$PDF_KEY.live.rows"
    PDF_ACTIVE="$PDF_CACHE_DIR/pdf-active-$PDF_KEY.json"
    PDF_PROGRESS="$PDF_CACHE_DIR/$PDF_KEY.progress.json"
}

pdf_cancel() {
    local count
    count=$(python3 "$PDF_SEARCH_HELPER" cancel --cache-dir "$PDF_CACHE_DIR") || return 1
    notify "Cancelled $count active PDF search(es)."
}

pdf_choose_directory() {
    local choice
    while true; do
        choice=$({
            printf '%s │ default PDF folder (%s)\n' "$PDF_DEFAULT_LABEL" "$PDF_DEFAULT_DIR"
            [[ "$PDF_DEFAULT_DIR" == "$HOME/Documents" ]] || printf 'All Documents │ search every PDF under Documents\n'
            printf 'Home (~) │ search PDFs anywhere in your home folder\n'
            printf 'Choose directory │ browse or enter a different folder\n'
        } | rofi_menu 'PDF search location' -no-custom \
            -mesg 'The selected folder and its subfolders will be searched · Esc: query · Alt+B: Search') || return 1
        choice=${choice%% │ *}
        case "$choice" in
            "$PDF_DEFAULT_LABEL")
                [[ -d "$PDF_DEFAULT_DIR" ]] || {
                    notify "PDF directory does not exist: $PDF_DEFAULT_DIR"
                    return 1
                }
                printf '%s\n' "$PDF_DEFAULT_DIR"
                return 0
                ;;
            'All Documents') printf '%s\n' "$HOME/Documents"; return 0 ;;
            'Home (~)') printf '%s\n' "$HOME"; return 0 ;;
            'Choose directory')
                select_directory && return 0
                global_back_requested && return 1
                ;;
            *) return 1 ;;
        esac
    done
}

pdf_choose_match_mode() {
    local choice
    choice=$(printf '%s\n' \
        'All words │ every word somewhere in the PDF' \
        'Exact phrase │ the whole phrase, in order' \
        'Regular expression │ pattern over extracted PDF text' |
        rofi_menu 'PDF match type' -no-custom \
            -mesg 'Choose how PDF text is matched · Esc: location · Alt+B: Search') || return 1
    case "$choice" in
        'All words │ every word somewhere in the PDF') printf 'words\n' ;;
        'Exact phrase │ the whole phrase, in order') printf 'phrase\n' ;;
        'Regular expression │ pattern over extracted PDF text') printf 'regex\n' ;;
        *) return 1 ;;
    esac
}

pdf_open_record() {
    local record=$1 file page
    file=$(jq -r '.file' <<< "$record")
    page=$(jq -r '.page // empty' <<< "$record")
    [[ -f "$file" ]] || { notify "PDF no longer exists: $file"; return 1; }
    command -v "$PDF_VIEWER" >/dev/null 2>&1 || { notify "PDF viewer is unavailable: $PDF_VIEWER"; return 1; }
    record_recent_files "$file"
    if [[ -n "$page" ]]; then
        if [[ "$PDF_VIEWER" == sioyek ]]; then
            sioyek --new-window --page "$page" "$file" >/dev/null 2>&1 &
        else
            "$PDF_VIEWER" "$file" >/dev/null 2>&1 &
        fi
    else
        "$PDF_VIEWER" "$file" >/dev/null 2>&1 &
    fi
}

pdf_record_for_id() {
    local records=$1 id=$2
    jq -c --argjson id "$id" 'select(.id == $id)' "$records" | head -n 1
}

pdf_preview_text() {
    local file=$1 snippet=${2:-} return_to=${3:-PDF results} focus_line=${4:-0}
    local text_file selected_row total_lines start end context_row message status=0
    local -a context_args=() full_args=()
    [[ -f "$file" ]] || { notify "PDF no longer exists: $file"; return 1; }
    text_file=$(mktemp) || return 1
    # A separate subshell keeps the temporary text and cleanup local to this preview.
    (
        trap 'rm -f -- "$text_file"' EXIT
        if ! (set -o pipefail; pdftotext -enc UTF-8 -q -- "$file" - 2>/dev/null | tr '\f' '\n' > "$text_file"); then
            notify "Could not extract text from $(basename -- "$file")"
            return 1
        fi
        grep -q '[^[:space:]]' "$text_file" || {
            notify "No extractable text in $(basename -- "$file")"
            return 0
        }
        total_lines=$(awk 'END { print NR }' "$text_file")

        # PDF search snippets are normalized text, so look for the same text in
        # the full extraction. If it is absent, let Rofi start at the first row.
        if [[ $focus_line =~ ^[1-9][0-9]*$ ]]; then
            selected_row=$((focus_line - 1))
        elif [[ -n $snippet ]]; then
            selected_row=$(PDF_PREVIEW_SNIPPET="$snippet" awk '
                BEGIN {
                    needle = ENVIRON["PDF_PREVIEW_SNIPPET"]
                    gsub(/[[:space:]]+/, " ", needle)
                }
                {
                    line = $0
                    gsub(/[[:space:]]+/, " ", line)
                    if (index(line, needle) > 0) { print NR - 1; exit }
                }
            ' "$text_file")
        fi

        start=1
        message="First 1000 lines · Enter: full text · Esc: $return_to"
        if [[ $selected_row =~ ^[0-9]+$ ]]; then
            start=$((selected_row + 1 > 500 ? selected_row + 1 - 500 : 1))
            message="1000 lines around match · Enter: full text · Esc: $return_to"
            full_args=(-selected-row "$selected_row" -async-pre-read "$((selected_row + 1))")
        fi
        end=$((start + 999))
        if (( end > total_lines )); then
            end=$total_lines
            start=$((end > 1000 ? end - 999 : 1))
        fi
        if [[ $selected_row =~ ^[0-9]+$ ]]; then
            context_row=$((selected_row + 1 - start))
            context_args=(-selected-row "$context_row" -async-pre-read "$((context_row + 1))")
        fi
        if (( total_lines <= 1000 )); then
            message="Complete extracted text ($total_lines lines) · Enter or Esc: $return_to"
        fi

        while true; do
            status=0
            (set +o pipefail; sed -n "${start},${end}p" "$text_file" |
                rofi_menu "PDF text: $(basename -- "$file")" -no-custom "${context_args[@]}" \
                    -mesg "$message · Alt+B: Search" >/dev/null) || status=$?
            global_back_requested && return 42
            [[ $status == 0 && $total_lines -gt 1000 ]] || return 0

            status=0
            rofi_menu "Full PDF text: $(basename -- "$file")" -input "$text_file" -no-custom \
                "${full_args[@]}" -mesg 'Complete extracted text · Type to filter · Enter: close · Esc: 1000 lines · Alt+B: Search' >/dev/null || status=$?
            global_back_requested && return 42
            [[ $status == 0 ]] && return 0
        done
    )
}

pdf_action() {
    local selected=$1 records=$2 record action file page snippet dir id review_status
    local -a ids=() files=()
    while IFS= read -r row; do
        id=${row%%$'\t'*}
        [[ $id =~ ^[0-9]+$ ]] && ids+=("$id")
    done <<< "$selected"
    (( ${#ids[@]} > 0 )) || return 0
    record=$(pdf_record_for_id "$records" "${ids[0]}")
    [[ -n "$record" ]] || { notify 'PDF result is no longer available'; return 1; }
    file=$(jq -r '.file' <<< "$record")
    page=$(jq -r '.page // empty' <<< "$record")
    snippet=$(jq -r '.snippet // empty' <<< "$record")

    while true; do
        action=$(printf '%s\n' \
            'Open current PDF │ viewer opens at match; return to results' \
            'Preview PDF text (Rofi) │ read extracted text around match' \
            'Quick page preview │ short text from matched page' \
            'Open selected PDFs │ launch all marked files at once' \
            'Review selected PDFs │ open one → read → Rofi chooses next' \
            'Review all matching PDFs │ review every matching file in order' \
            'Open all matching PDFs │ launch a batch; confirm if over 10' \
            'Open containing directory │ file manager at this PDF' \
            'Copy PDF path │ clipboard gets full filename' \
            'Copy PDF:page │ clipboard gets filename and page' |
            rofi_menu 'PDF action' -no-custom \
                -mesg 'Single Enter on results keeps the open → results loop · Review creates an open → read → Rofi queue · Esc: results') || {
                global_back_requested && return 42
                return 0
            }
        action=${action%% │ *}
        case "$action" in
            'Open current PDF') pdf_open_record "$record" ;;
            'Preview PDF text (Rofi)')
                pdf_preview_text "$file" "$snippet"
                global_back_requested && return 42
                continue
                ;;
            'Quick page preview')
                [[ -n "$page" ]] || page=1
                local preview status=0
                preview=$(pdftotext -f "$page" -l "$page" "$file" - 2>/dev/null | head -c 6000)
                rofi -e "${preview:-No extractable text on this page}" "${ROFI_OPTION[@]}" \
                    "${ROFI_BACK_BINDING[@]}" || status=$?
                [[ $status == 15 ]] && : > "$NAV_BACK_FILE"
                global_back_requested && return 42
                continue
                ;;
        'Open selected PDFs')
            local selected_record
            local -A opened=()
            for id in "${ids[@]}"; do
                selected_record=$(pdf_record_for_id "$records" "$id")
                [[ -n "$selected_record" ]] || continue
                file=$(jq -r '.file' <<< "$selected_record")
                [[ -v opened["$file"] ]] && continue
                opened["$file"]=1
                pdf_open_record "$selected_record"
            done
            ;;
        'Review selected PDFs')
            pdf_review_files "$records" "${ids[@]}"
            review_status=$?
            [[ $review_status == 42 || $review_status == 43 ]] && return "$review_status"
            ;;
        'Review all matching PDFs')
            pdf_review_files "$records"
            review_status=$?
            [[ $review_status == 42 || $review_status == 43 ]] && return "$review_status"
            ;;
        'Open all matching PDFs') pdf_open_all "$records" ;;
        'Open containing directory')
            dir=$(dirname -- "$file")
            xdg-open "$dir"
            ;;
        'Copy PDF path') copy_text "$file" ;;
        'Copy PDF:page') copy_text "$file:${page:-1}" ;;
        esac
        global_back_requested && return 42
        return 0
    done
}

pdf_open_all() {
    local records=$1 count choice file
    local -a files=()
    mapfile -d '' -t files < <(jq -j 'select(.kind == "file") | .file, "\u0000"' "$records")
    count=${#files[@]}
    (( count > 0 )) || { notify 'No matching PDFs'; return 0; }
    if (( count > 10 )); then
        choice=$(printf '%s\n' 'Open first 10' "Open all $count" 'Cancel' |
            rofi_menu "Open $count PDFs?" -no-custom) || return 0
        case "$choice" in
            'Open first 10') files=("${files[@]:0:10}") ;;
            "Open all $count") ;;
            *) return 0 ;;
        esac
    fi
    for file in "${files[@]}"; do
        [[ -f "$file" ]] || continue
        record_recent_files "$file"
        "$PDF_VIEWER" "$file" >/dev/null 2>&1 &
    done
}

pdf_review_files() {
    local records=$1 file choice window_id before after state index=0 selected_id selected_record status
    shift
    local -a files=() choices=()
    local -A seen=()
    if [[ ${1:-} == --files ]]; then
        shift
        files=("$@")
    elif (( $# > 0 )); then
        for selected_id in "$@"; do
            selected_record=$(pdf_record_for_id "$records" "$selected_id")
            [[ -n "$selected_record" ]] || continue
            file=$(jq -r '.file' <<< "$selected_record")
            [[ -v seen["$file"] ]] && continue
            seen["$file"]=1
            files+=("$file")
        done
    else
        mapfile -d '' -t files < <(jq -j 'select(.kind == "file") | .file, "\u0000"' "$records")
    fi
    (( ${#files[@]} > 0 )) || { notify 'No matching PDFs to review'; return 0; }
    state="$PDF_CACHE_DIR/review-$(printf '%s\0' "$records" "${files[@]}" | sha256sum | cut -d' ' -f1).position"
    # Keep the exact queue beside its position so Search can resume it directly.
    printf '%s\0' "$records" "${files[@]}" > "$state.meta"
    if [[ -f "$state" ]]; then
        read -r index < "$state"
        [[ $index =~ ^[0-9]+$ ]] || index=0
        (( index < ${#files[@]} )) || index=0
    fi
    while (( index < ${#files[@]} )); do
        file=${files[index]}
        printf '%s\n' "$index" > "$state"
        if [[ ! -f $file ]]; then
            notify "PDF is no longer available: $file"
            ((index++))
            continue
        fi
        command -v "$PDF_VIEWER" >/dev/null 2>&1 || {
            notify "PDF viewer is unavailable: $PDF_VIEWER"
            return 1
        }
        record_recent_files "$file"
        before=
        [[ $PDF_VIEWER == sioyek ]] && before=$(wmctrl -lx 2>/dev/null | awk 'tolower($3 $4) ~ /sioyek/ {print $1}')
        if [[ $PDF_VIEWER == sioyek ]]; then
            sioyek --new-window "$file" >/dev/null 2>&1 &
        else
            "$PDF_VIEWER" "$file" >/dev/null 2>&1 &
        fi
        window_id=
        if [[ $PDF_VIEWER == sioyek ]] && command -v wmctrl >/dev/null 2>&1; then
            for _ in {1..20}; do
                after=$(wmctrl -lx 2>/dev/null | awk 'tolower($3 $4) ~ /sioyek/ {print $1}')
                window_id=$(comm -13 <(printf '%s\n' "$before" | sort) \
                    <(printf '%s\n' "$after" | sort) | head -n 1)
                [[ -n $window_id ]] && break
                sleep 0.1
            done
        fi
        if command -v dunstify >/dev/null 2>&1; then
            choice=$(dunstify -a 'i3 PDF review' -t 0 \
                --action='default,Show review choices in Rofi' \
                --action='pause,Pause review' \
                'PDF open for review' \
                "$((index + 1))/${#files[@]} · $(basename -- "$file") · Ctrl+Alt+Shift+Space: Rofi choices") || choice=pause
        else
            choice=pause
        fi
        if [[ $choice == pause ]]; then
            notify 'PDF review saved · Search → Resume last review continues it'
            return 43
        fi

        while true; do
            choices=()
            [[ -n $window_id ]] && choices+=('Close this PDF and review next')
            choices+=('Review next PDF (keep this open)' 'Reopen this PDF' 'Pause review' 'Finish review')
            status=0
            choice=$(printf '%s\n' "${choices[@]}" |
                rofi_menu "Reviewed $((index + 1))/${#files[@]} · $(basename -- "$file")" -no-custom \
                    -mesg 'Next opens one PDF · Pause saves this position · Esc: PDF results · Alt+B: Search') || status=$?
            [[ $status == 15 ]] && return 42
            [[ $status == 0 ]] || return 0
            case $choice in
                'Close this PDF and review next')
                    [[ -n $window_id ]] && wmctrl -ic "$window_id" 2>/dev/null || true
                    ((index++))
                    break
                    ;;
                'Review next PDF (keep this open)') ((index++)); break ;;
                'Reopen this PDF') break ;;
                'Pause review')
                    notify 'PDF review saved · Search → Resume last review continues it'
                    return 43
                    ;;
                'Finish review') rm -f -- "$state" "$state.meta"; return 0 ;;
            esac
        done
    done
    rm -f -- "$state" "$state.meta"
    notify 'PDF review complete'
}

pdf_show_pages() {
    local records=$1 file=$2 selected status=0 id record action_status
    local -a rows=()
    mapfile -t rows < <(jq -r --arg file "$file" \
        'select(.kind == "match" and .file == $file) | "\(.id | tostring | ("000000" + .)[-6:])\t p\(.page) \(.snippet | gsub("[\\r\\n\\t]"; " "))"' "$records")
    (( ${#rows[@]} > 0 )) || { notify 'No page excerpts for this PDF'; return 0; }
    while true; do
        status=0
        selected=$(set +o pipefail; printf '%s\n' "${rows[@]}" | rofi_menu "Pages: $(basename -- "$file")" \
            -no-custom -format s -kb-custom-3 'Alt+a' "${ROFI_BACK_BINDING[@]}" \
            -mesg 'Enter: open page · Alt+A: actions · Alt+B: Search · Esc: PDF list') || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 || $status == 12 ]] || return 0
        id=${selected%%$'\t'*}
        [[ $id =~ ^[0-9]+$ ]] || return 0
        record=$(pdf_record_for_id "$records" "$id")
        [[ -n "$record" ]] || { notify 'PDF result is no longer available'; return 1; }
        if [[ $status == 12 ]]; then
            pdf_action "$selected" "$records"
            action_status=$?
            [[ $action_status == 42 || $action_status == 43 ]] && return "$action_status"
            global_back_requested && return 42
        else
            pdf_open_record "$record"
        fi
    done
}

pdf_show_results() {
    local key=$1 worker selected records display first_line clean_selected row id record file progress page_status
    local last_filter='' last_selection='' rofi_status=0 action_status
    local -a rofi_args
    PDF_KEY=$key
    PDF_RECORDS="$PDF_CACHE_DIR/$key.jsonl"
    PDF_DISPLAY="$PDF_CACHE_DIR/$key.rows"
    PDF_LIVE_RECORDS="$PDF_CACHE_DIR/$key.live.jsonl"
    PDF_LIVE_DISPLAY="$PDF_CACHE_DIR/$key.live.rows"
    PDF_META="$PDF_CACHE_DIR/$key.meta.json"
    PDF_ACTIVE="$PDF_CACHE_DIR/pdf-active-$key.json"
    PDF_PROGRESS="$PDF_CACHE_DIR/$key.progress.json"
    while true; do
        worker=$(python3 "$PDF_SEARCH_HELPER" status --active "$PDF_ACTIVE" 2>/dev/null) || worker=
        records=$PDF_RECORDS
        display=$PDF_DISPLAY
        rofi_args=(-multi-select -no-custom -format "f"$'\t'"s")
        [[ -n "$last_filter" ]] && rofi_args+=(-filter "$last_filter")
        [[ -n "$last_selection" ]] && rofi_args+=(-select "$last_selection")
        rofi_status=0
        if [[ -n "$worker" ]]; then
            records=$PDF_LIVE_RECORDS
            display=$PDF_LIVE_DISPLAY
            progress=$(jq -r '"Scanned \(.scanned // 0) PDFs · \(.files // 0) matches · \(.skipped // 0) skipped · \(.seconds // 0)s"' "$PDF_PROGRESS" 2>/dev/null) || progress='Starting scan'
            selected=$(set +o pipefail; {
                printf '↻ Refresh results\n'
                [[ -f "$display" ]] && awk -F '\t' 'index($2, "PDF ") == 1' "$display"
                :
            } | rofi_menu 'PDF results (scanning)' "${rofi_args[@]}" \
                -kb-custom-1 'Alt+r' \
                -kb-custom-2 'Alt+p' -kb-custom-3 'Alt+a' "${ROFI_BACK_BINDING[@]}" \
                    -mesg "$progress · Enter: open one, then return here · Shift+Enter: mark multiple · Alt+A: review queue/actions · Alt+P: pages · Alt+R: refresh · Esc: back") || rofi_status=$?
        else
            [[ -f "$display" ]] || { notify 'PDF search ended without results'; break; }
            [[ -s "$display" ]] || {
                progress=$(jq -r '"Scanned \(.scanned // 0) PDFs; \(.skipped // 0) could not be read"' "$PDF_META" 2>/dev/null) || progress='No extractable matches'
                notify "No matching PDF text found. $progress"
                break
            }
            progress=$(jq -r '"\(.files // 0) matching PDFs · \(.matches // 0) excerpts · \(.scanned // 0) scanned"' "$PDF_META" 2>/dev/null) || progress=''
            selected=$(set +o pipefail; awk -F '\t' 'index($2, "PDF ") == 1' "$display" |
                rofi_menu 'PDF results' "${rofi_args[@]}" \
                    -kb-custom-2 'Alt+p' -kb-custom-3 'Alt+a' "${ROFI_BACK_BINDING[@]}" \
                    -mesg "$progress · Enter: open one, then return here · Shift+Enter: mark multiple · Alt+A: open → read → Rofi queue · Alt+P: pages · Esc: back") || rofi_status=$?
        fi
        [[ $rofi_status == 15 ]] && return 42
        [[ "$rofi_status" == 0 || "$rofi_status" == 10 || "$rofi_status" == 11 || "$rofi_status" == 12 ]] || break
        [[ -n "$selected" ]] || { [[ "$rofi_status" == 10 ]] && continue; break; }
        first_line=${selected%%$'\n'*}
        if [[ "$first_line" == *$'\t'* ]]; then
            last_filter=${first_line%%$'\t'*}
            clean_selected=$(printf '%s\n' "$selected" | cut -f2-)
        else
            clean_selected=$selected
        fi
        while IFS= read -r row; do
            id=${row%%$'\t'*}
            if [[ $id =~ ^[0-9]+$ ]]; then
                last_selection=$row
                break
            fi
        done <<< "$clean_selected"
        [[ "$rofi_status" == 10 || "$clean_selected" == '↻ Refresh results' ]] && continue
        [[ -f "$records" ]] || records=$PDF_RECORDS
        id=${clean_selected%%$'\t'*}
        [[ $id =~ ^[0-9]+$ ]] || continue
        record=$(pdf_record_for_id "$records" "$id")
        [[ -n "$record" ]] || { notify 'PDF result is no longer available'; continue; }
        file=$(jq -r '.file' <<< "$record")
        case "$rofi_status" in
            11)
                pdf_show_pages "$records" "$file"
                page_status=$?
                [[ $page_status == 42 || $page_status == 43 ]] && return "$page_status"
                ;;
            12)
                pdf_action "$clean_selected" "$records"
                action_status=$?
                [[ $action_status == 42 || $action_status == 43 ]] && return "$action_status"
                ;;
            0)
                if [[ "$clean_selected" == *$'\n'* ]]; then
                    pdf_action "$clean_selected" "$records"
                    action_status=$?
                    [[ $action_status == 42 || $action_status == 43 ]] && return "$action_status"
                else
                    pdf_open_record "$record"
                fi
                ;;
        esac
        global_back_requested && return 42
    done
}

pdf_attach_running() {
    local include_new=${1:-no} active_json task key pid query mode directory scanned files selected rofi_status count cancelled=no
    local -a tasks=() rows=() keys=()
    while true; do
        tasks=() rows=() keys=()
        active_json=$(python3 "$PDF_SEARCH_HELPER" active --cache-dir "$PDF_CACHE_DIR") || {
            notify 'Could not list running PDF searches'
            return 1
        }
        mapfile -t tasks < <(jq -r '.[] | [.key, (.pid | tostring), .query, .mode, .directory, (.scanned | tostring), (.files | tostring)] | @tsv' <<< "$active_json")
        if (( ${#tasks[@]} == 0 )); then
            if [[ "$cancelled" == yes ]]; then
                return
            elif [[ "$include_new" == yes ]]; then
                pdf_search choose
                return $?
            else
                notify 'No PDF searches are running'
            fi
            return
        fi
        if [[ "$include_new" == yes ]]; then
            rows+=('Start new PDF search')
            keys+=('new')
        fi
        for task in "${tasks[@]}"; do
            IFS=$'\t' read -r key pid query mode directory scanned files <<< "$task"
            case "$mode" in
                words) mode='All words' ;;
                phrase) mode='Exact phrase' ;;
                regex) mode='Regex' ;;
            esac
            if [[ "$directory" == "$HOME" ]]; then
                directory='~'
            elif [[ "$directory" == "$HOME/"* ]]; then
                directory="~/${directory#"$HOME/"}"
            fi
            rows+=("[$mode] $query  ·  $directory  ·  $scanned scanned  ·  $files PDFs")
            keys+=("$key")
        done
        rofi_status=0
        selected=$(set +o pipefail; printf '%s\n' "${rows[@]}" |
            rofi_menu 'Running PDF searches' -no-custom -format i \
                -kb-custom-4 'Alt+c' "${ROFI_BACK_BINDING[@]}" \
                -mesg 'Enter: attach · Alt+C: cancel selected scan · Alt+B: Search · Esc: back') || rofi_status=$?
        [[ $rofi_status == 15 ]] && return 42
        [[ $rofi_status == 0 || $rofi_status == 13 ]] || return 0
        [[ $selected =~ ^[0-9]+$ && $selected -lt ${#keys[@]} ]] || continue
        key=${keys[selected]}
        if [[ $key == new ]]; then
            if [[ $rofi_status == 0 ]]; then
                pdf_search choose
                rofi_status=$?
                [[ $rofi_status == 42 || $rofi_status == 43 ]] && return "$rofi_status"
                global_back_requested && return 42
            fi
            # Escape from the new-search flow returns to the running task list.
            continue
        fi
        [[ $key =~ ^[0-9a-f]{64}$ ]] || continue
        if [[ $rofi_status == 13 ]]; then
            count=$(python3 "$PDF_SEARCH_HELPER" cancel --cache-dir "$PDF_CACHE_DIR" --key "$key") || return 1
            cancelled=yes
            if [[ $count == 1 ]]; then
                notify 'PDF search cancelled'
            else
                notify 'PDF search already finished'
            fi
            continue
        fi
        pdf_show_results "$key"
        rofi_status=$?
        [[ $rofi_status == 42 || $rofi_status == 43 ]] && return "$rofi_status"
        # Escape from results goes back to the running task list.
    done
}

pdf_search_execute() {
    local directory=$1 query=$2 mode=$3 batch=$4 max_files=$5 force=$6
    local worker attempt
    pdf_cache_paths "$directory" "$query" "$mode" "$max_files"

    worker=$(python3 "$PDF_SEARCH_HELPER" status --active "$PDF_ACTIVE" 2>/dev/null) || worker=
    if [[ -n "$worker" ]]; then
        if [[ "$batch" == all ]]; then
            notify 'This PDF search is still running'
            return 0
        fi
        pdf_show_results "$PDF_KEY"
        return $?
    fi

    if [[ "$force" != yes && -f "$PDF_META" && -f "$PDF_RECORDS" && -f "$PDF_DISPLAY" ]]; then
        local choice
        choice=$(printf '%s\n' 'Show saved results' 'Search again' |
            rofi_menu 'PDF search already saved' -no-custom) || return 0
        [[ "$choice" == 'Show saved results' ]] && {
            [[ "$batch" == all ]] && pdf_open_all "$PDF_RECORDS" || pdf_show_results "$PDF_KEY"
            return
        }
        [[ "$choice" == 'Search again' ]] || return 0
    fi

    : > "$PDF_LIVE_RECORDS"
    : > "$PDF_LIVE_DISPLAY"
    rm -f -- "$PDF_PROGRESS"
    python3 "$PDF_SEARCH_HELPER" scan --directory "$directory" --query "$query" \
        --mode "$mode" --records "$PDF_LIVE_RECORDS" --display "$PDF_LIVE_DISPLAY" \
        --cache-records "$PDF_RECORDS" --cache-display "$PDF_DISPLAY" \
        --meta "$PDF_META" --active "$PDF_ACTIVE" --progress "$PDF_PROGRESS" \
        --max-files "$max_files" &
    worker=$!
    if [[ "$batch" == all ]]; then
        notify 'Searching PDFs before opening matches...'
        wait "$worker" || { notify 'PDF search failed or was cancelled'; return 1; }
        pdf_open_all "$PDF_RECORDS"
    else
        # Let the worker publish its identity before the results view checks it.
        for (( attempt=0; attempt<20; attempt++ )); do
            python3 "$PDF_SEARCH_HELPER" status --active "$PDF_ACTIVE" --quiet 2>/dev/null && break
            kill -0 "$worker" 2>/dev/null || break
            sleep 0.05
        done
        pdf_show_results "$PDF_KEY"
    fi
}

pdf_search() {
    local scope=${1:-choose} batch=${2:-no} query_override=${3:-}
    local directory_override=${4:-} mode_override=${5:-} max_files=${6:--1} force=${7:-no}
    local stage=query directory query mode status
    local directory_picker=no mode_picker=no
    [[ -z "$directory_override" && $scope != default ]] && directory_picker=yes
    [[ $scope == choose && -z "$mode_override" ]] && mode_picker=yes

    while true; do
        case $stage in
            query)
                if [[ -n "$query_override" ]]; then
                    query=$query_override
                else
                    query=$(rofi_menu 'Search PDF text' -filter "${query:-}" \
                        -mesg 'Type text found inside PDFs · Next: folder and match type · Esc: PDF tools · Alt+B: Search') || return 0
                    [[ -n "$query" ]] || return 0
                fi
                stage=directory
                ;;
            directory)
                if [[ -n "$directory_override" ]]; then
                    directory=$directory_override
                elif [[ $scope == default ]]; then
                    directory=$PDF_DEFAULT_DIR
                elif [[ $scope == choose ]]; then
                    directory=$(pdf_choose_directory) || {
                        global_back_requested && return 42
                        [[ -n "$query_override" ]] && return 0
                        stage=query
                        continue
                    }
                else
                    directory=$(select_directory) || {
                        global_back_requested && return 42
                        [[ -n "$query_override" ]] && return 0
                        stage=query
                        continue
                    }
                fi
                [[ -d "$directory" ]] || { notify "Directory does not exist: $directory"; stage=query; continue; }
                directory=$(realpath -- "$directory")
                stage=match
                ;;
            match)
                if [[ $mode_picker == yes ]]; then
                    mode=$(pdf_choose_match_mode) || {
                        global_back_requested && return 42
                        if [[ $directory_picker == yes ]]; then
                            stage=directory
                        elif [[ -z "$query_override" ]]; then
                            stage=query
                        else
                            return 0
                        fi
                        continue
                    }
                else
                    mode=${mode_override:-words}
                fi
                stage=run
                ;;
            run)
                pdf_search_execute "$directory" "$query" "$mode" "$batch" "$max_files" "$force"
                status=$?
                [[ $status == 42 || $status == 43 ]] && return "$status"
                global_back_requested && return 42
                [[ $batch == all ]] && return "$status"
                if [[ $mode_picker == yes ]]; then
                    stage=match
                elif [[ $directory_picker == yes ]]; then
                    stage=directory
                elif [[ -z "$query_override" ]]; then
                    stage=query
                else
                    return "$status"
                fi
                ;;
        esac
    done
}

pdf_view_saved() {
    local meta row created query mode count directory when key label selected status=0
    local -a entries=() rows=() keys=() saved=()
    shopt -s nullglob
    for meta in "$PDF_CACHE_DIR"/*.meta.json; do
        row=$(jq -r '[.created, .query, .mode, (.files | tostring), .directory] | @tsv' "$meta") || continue
        IFS=$'\t' read -r created query mode count directory <<< "$row"
        [[ -n "$created" && -n "$query" ]] || continue
        case "$mode" in
            words) mode='All words' ;;
            phrase) mode='Exact phrase' ;;
            regex) mode='Regex' ;;
        esac
        when=$(date -d "$created" '+%b %d %H:%M' 2>/dev/null) || when=${created:0:16}
        if [[ "$directory" == "$HOME" ]]; then
            directory='~'
        elif [[ "$directory" == "$HOME/"* ]]; then
            directory="~/${directory#"$HOME/"}"
        fi
        key=$(basename "$meta" .meta.json)
        label="[$mode] $query  ·  $directory  ·  $count PDFs  ·  $when"
        entries+=("$created"$'\t'"$key"$'\t'"$label")
    done
    shopt -u nullglob
    (( ${#entries[@]} > 0 )) || { notify 'No saved PDF searches'; return 0; }
    mapfile -t entries < <(printf '%s\n' "${entries[@]}" | LC_ALL=C sort -r)
    for row in "${entries[@]}"; do
        key=${row#*$'\t'}
        keys+=("${key%%$'\t'*}")
        rows+=("${row#*$'\t'*$'\t'}")
    done
    while true; do
        status=0
        selected=$(printf '%s\n' "${rows[@]}" |
            rofi_menu 'Saved PDF searches' -no-custom -format i \
                -kb-custom-1 'Alt+r' "${ROFI_BACK_BINDING[@]}" \
                -mesg 'Enter: open saved results · Alt+R: refresh selected search · Esc: PDF tools · Alt+B: Search') || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 || $status == 10 ]] || return 0
        [[ $selected =~ ^[0-9]+$ ]] || continue
        key=${keys[selected]}
        [[ $key =~ ^[0-9a-f]{64}$ ]] || continue
        if [[ $status == 0 ]]; then
            pdf_show_results "$key"
        else
            mapfile -d '' -t saved < <(jq -j '.query, "\u0000", .directory, "\u0000", .mode, "\u0000", ((.max_files // -1) | tostring), "\u0000"' "$PDF_CACHE_DIR/$key.meta.json")
            (( ${#saved[@]} == 4 )) || { notify 'Could not read saved PDF search'; return 1; }
            pdf_search custom no "${saved[0]}" "${saved[1]}" "${saved[2]}" "${saved[3]}" yes
        fi
        status=$?
        [[ $status == 42 || $status == 43 ]] && return "$status"
        global_back_requested && return 42
    done
}

pdf_open_by_name() {
    local directory clipboard choice file
    clipboard=$(xclip -o -selection clipboard 2>/dev/null || true)
    if [[ -f "$clipboard" && "${clipboard,,}" == *.pdf ]]; then
        pdf_open_record "$(jq -nc --arg file "$clipboard" '{file: $file, page: null}')" &&
            notify "Opened PDF from clipboard: $(basename -- "$clipboard")"
        return
    fi
    while true; do
        directory=$(pdf_choose_directory) || return 0
        choice=$(
            { [[ -f "$clipboard" && "${clipboard,,}" == *.pdf ]] && printf '%s\n' "$clipboard"
              find "$directory" -type f -iname '*.pdf' -print; } |
            rofi_menu 'Open PDF by filename or path'
        ) || {
            global_back_requested && return 42
            continue
        }
        [[ -n "$choice" ]] && break
    done
    file=${choice/#\~/$HOME}
    [[ "$file" == /* ]] || file="$directory/$file"
    [[ -f "$file" && "${file,,}" == *.pdf ]] || {
        notify "PDF does not exist: $file"
        return 1
    }
    pdf_open_record "$(jq -nc --arg file "$file" '{file: $file, page: null}')"
}

pdf_open_clipboard_only() {
    local clipboard
    clipboard=$(xclip -o -selection clipboard 2>/dev/null || true)
    if [[ ! -f $clipboard || ${clipboard,,} != *.pdf ]]; then
        notify 'Clipboard has no PDF path · Use Files by name with the PDF type filter'
        return 0
    fi
    pdf_open_record "$(jq -nc --arg file "$clipboard" '{file: $file, page: null}')" &&
        notify "Opened PDF from clipboard: $(basename -- "$clipboard")"
}

pdf_command() {
    case ${1:-} in
        --pdf-search) pdf_attach_running yes ;;
        --pdf-attach) pdf_attach_running ;;
        --pdf-search-default) pdf_search default ;;
        --pdf-search-dir) pdf_search directory ;;
        --pdf-search-all) pdf_search default all ;;
        --pdf-search-dir-all) pdf_search directory all ;;
        --pdf-search-compat)
            shift
            PDF_VIEWER=${4:-sioyek}
            if [[ -n ${2:-} ]]; then
                pdf_search custom "${3:-no}" "${1:-}" "$2" words "${5:--1}"
            else
                pdf_search default "${3:-no}" "${1:-}" "" words "${5:--1}"
            fi
            ;;
        --pdf-open) pdf_open_by_name ;;
        --pdf-view) pdf_view_saved ;;
        --pdf-cancel) pdf_cancel ;;
        *) return 2 ;;
    esac
}
