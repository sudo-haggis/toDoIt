#!/bin/bash

# toDoIt - A simple TODO finder for your projects
# Searches for :TODO-N (legacy) and TODO-N: (noteIt) style markers in your codebase
# :TODO-6 maybe we should search git commit messages, most will be commiting todo notes from the files, but could be a worthwhile list?

# Default configuration
MAX_DEPTH=5
CONTEXT_LINES=0
DEEP_SEARCH=false
PRIORITY_SEARCH=false
DEFAULT_PRIORTY=3
PRIORITY_LEVEL=10
SEARCHABLE_EXTENSIONS=("txt" "js" "ts" "tsx" "jsx" "md" "py" "css" "html" "php" "sh" "bash" "c" "cpp" "h" "go" "rs" "java" "rb" "yml" "yaml" "json" "xml")


# Colors for output
BLUE='\033[0;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Display help
show_help() {
    cat << EOF
Usage: toDoIt.sh [OPTIONS]

A simple tool to find all :TODO-N and TODO-N: items in your project.

OPTIONS:
    -L <number>    Show <number> lines after each TODO for context
    -d             Deep search (no depth limit, default is 5 levels)
    -h             Show this help message

EXAMPLES:
    toDoIt.sh              # Basic search
    toDoIt.sh -L 2         # Show 2 lines after each TODO
    toDoIt.sh -d           # Search all subdirectories
    toDoIt.sh -d -L 1      # Deep search with 1 line context

IGNORE FILES:
    Uses .todoignore if present, otherwise falls back to .gitignore
EOF
}

# Parse command line arguments
parse_args() {
    while getopts "p:L:dh" opt; do
        case $opt in
            p) 
                PRIORITY_LEVEL="$OPTARG"
                if ! [[ "$PRIORITY_LEVEL" =~ ^[0-9]+$ ]]; then
                    echo "Priority requires a maximum priority to cut off"
                    exit 1
                fi
                PRIORITY_SEARCH=true
                ;;
            L)
                CONTEXT_LINES="$OPTARG"
                if ! [[ "$CONTEXT_LINES" =~ ^[0-9]+$ ]]; then
                    echo "Error: -L requires a numeric argument"
                    exit 1
                fi
                ;;
            d)
                DEEP_SEARCH=true
                MAX_DEPTH=999
                ;;
            h)
                show_help
                exit 0
                ;;
            \?)
                echo "Invalid option: -$OPTARG" >&2
                show_help
                exit 1
                ;;
        esac
    done
}

# Load ignore patterns from file
load_ignore_patterns() {
    local ignore_file=""

    if [ -f ".todoignore" ]; then
        ignore_file=".todoignore"
    elif [ -f ".gitignore" ]; then
        ignore_file=".gitignore"
    fi

    if [ -n "$ignore_file" ]; then
        # Read patterns, skip comments and empty lines
        grep -v '^#' "$ignore_file" 2>/dev/null | grep -v '^[[:space:]]*$' || true
    fi
}

# Check if a path should be ignored
should_ignore() {
    local path="$1"
    local pattern

    # Always ignore .git directory
    if [[ "$path" == *"/.git"* ]] || [[ "$path" == ".git"* ]]; then
        return 0
    fi

    while IFS= read -r pattern; do
        [ -z "$pattern" ] && continue

        # Remove leading/trailing whitespace
        pattern=$(echo "$pattern" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')

        # Handle directory patterns (ending with /)
        if [[ "$pattern" == */ ]]; then
            pattern="${pattern%/}"
            if [[ "$path" == *"/$pattern"* ]] || [[ "$path" == "$pattern"* ]]; then
                return 0
            fi
        # Handle wildcard patterns
        elif [[ "$pattern" == *"*"* ]]; then
            if [[ "$path" == $pattern ]] || [[ "$path" == *"/$pattern" ]]; then
                return 0
            fi
        # Handle exact matches
        else
            if [[ "$path" == *"/$pattern" ]] || [[ "$path" == "$pattern" ]] || [[ "$path" == *"/$pattern/"* ]]; then
                return 0
            fi
        fi
    done <<< "$IGNORE_PATTERNS"

    return 1
}

# Check if file extension is searchable
is_searchable() {
    local file="$1"
    local extension="${file##*.}"

    # If no extension, skip
    [ "$file" = "$extension" ] && return 1

    for ext in "${SEARCHABLE_EXTENSIONS[@]}"; do
        if [ "$extension" = "$ext" ]; then
            return 0
        fi
    done

    return 1
}

# Search a file for TODO items
search_file() {
    local file="$1"
    local line_num
    local line_content
    local checkbox_state
    local todo_found=false
    local file_header_shown=false

    # Search for :TODO (case insensitive)
    while IFS= read -r line; do
        line_num=$(echo "$line" | cut -d: -f1)
        line_content=$(echo "$line" | cut -d: -f2-)

        # BASH_REMATCH gets array output from prevous regex, magical!
        # Branch 1: legacy :TODO-N, matches anywhere in the line (unchanged)
        if [[ "$line_content" =~ :TODO-([0-9]+) ]]; then
            todo_priority="${BASH_REMATCH[1]}" # get priority number

        # Branch 2: checkbox-prefixed - [ ]/[x]/[X]/[anything] TODO(-N): ...
        # TODO must be the leading token right after ']' (whitespace only between).
        # Capture ANY char in the brackets (fail-open) so an unrecognized state
        # (e.g. GFM's [~] for in-progress) still gets reported, not silently
        # dropped - only a literal x/X means "ticked, resolved, skip".
        elif [[ "$line_content" =~ ^[[:space:]]*-[[:space:]]*\[([^]])\][[:space:]]*TODO(-([0-9]+))?: ]]; then
            checkbox_state="${BASH_REMATCH[1]}"
            if [[ "$checkbox_state" == "x" || "$checkbox_state" == "X" ]]; then
                continue # ticked = resolved, skip before any output bookkeeping
            fi
            todo_priority="${BASH_REMATCH[3]:-$DEFAULT_PRIORTY}"

        # Branch 3: bare TODO-N: (noteIt convention), backward compatible -
        # TODO must lead the line, optionally after a plain "-" bullet with no
        # checkbox brackets
        elif [[ "$line_content" =~ ^[[:space:]]*(-[[:space:]]*)?TODO(-([0-9]+))?: ]]; then
            todo_priority="${BASH_REMATCH[3]:-$DEFAULT_PRIORTY}"

        # Branch 4: legacy :TODO (unranked), matches anywhere in the line (unchanged)
        elif [[ "$line_content" =~ :TODO ]]; then
            todo_priority=$DEFAULT_PRIORTY

        # Branch 5: grep prefilter matched but this isn't a real leading-token
        # marker (mid-sentence mention, backtick-quoted doc reference, etc.) - reject
        else
            continue
        fi

        if [ "$todo_priority" -gt "$PRIORITY_LEVEL" ]; then
            continue #skip with to big a number foir priority search
        fi

        # Show file header only if TODOs are found
        if [ "$file_header_shown" = false ]; then
            echo -e "\n${BLUE}========================================${NC}"
            echo -e "${GREEN}${file}${NC}"
            echo -e "${BLUE}========================================${NC}"
            file_header_shown=true
            TODO_COUNT=1
        fi

        echo -e "${YELLOW}TODO #${TODO_COUNT}${NC} - line: ${line_num}"
        echo "$line_content"

        # Show context lines if requested
        if [ "$CONTEXT_LINES" -gt 0 ]; then
            local start_line=$((line_num + 1))
            local end_line=$((line_num + CONTEXT_LINES))
            sed -n "${start_line},${end_line}p" "$file" 2>/dev/null | sed 's/^/    /'
        fi

        echo ""
        TODO_COUNT=$((TODO_COUNT + 1))
        todo_found=true
    done < <(grep -inE ':TODO(-[0-9]+)?|TODO(-[0-9]+)?:' "$file" 2>/dev/null || true)

    return 0
}

# Recursively search directories
search_directory() {
    local dir="$1"
    local depth="$2"

    # Check depth limit
    if [ "$depth" -gt "$MAX_DEPTH" ]; then
        return
    fi

    # Search files in current directory
    for item in "$dir"/*; do
        [ -e "$item" ] || continue

        local rel_path="${item#./}"

        # Check if should be ignored
        if should_ignore "$rel_path"; then
            continue
        fi

        if [ -f "$item" ]; then
            # It's a file - check if searchable and search it
            if is_searchable "$item"; then
                search_file "$item"
            fi
        elif [ -d "$item" ]; then
            # It's a directory - recurse into it
            search_directory "$item" $((depth + 1))
        fi
    done
}

# Main execution
main() {
    parse_args "$@"

    # Load ignore patterns into global variable
    IGNORE_PATTERNS=$(load_ignore_patterns)



    echo -e "\n${BLUE}========================================${NC}"
    #this is a cool way to print last few layers of curent dir, with auto feild splitter
    echo -e "${GREEN}Working dir : $(pwd | awk -F / '{print $(NF-2)"/"$(NF-1)"/"$(NF)}')${NC}" 
    echo -e "${GREEN}Searching for TODO items...${NC}"

    if [ "$PRIORITY_SEARCH" = true ]; then
        echo -e "${YELLOW}Priority seach enabled : ${BLUE}Level ${PRIORITY_LEVEL}${NC}"
    fi

    if [ "$DEEP_SEARCH" = true ]; then
        echo -e "${YELLOW}Deep search enabled (no depth limit)${NC}"
    else
        echo -e "${YELLOW}Search depth: ${BLUE}${MAX_DEPTH} levels${NC}"
    fi

    if [ "$CONTEXT_LINES" -gt 0 ]; then
        echo -e "${YELLOW}Showing ${CONTEXT_LINES} context lines${NC}"
    fi

    echo -e "${BLUE}========================================${NC}"
    # Start search from current directory
    search_directory "." 0

    echo -e "\n${GREEN}Search complete!${NC}"
}

# Run main
main "$@"
