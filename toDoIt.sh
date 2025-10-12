#!/bin/bash 
searchable_extensions=("txt" "js" "ts" "md" "py" "css" "html" "php")

for file in *; do 
    if [ -f "$file" ]; then 
        extension="${file##*.}"


        if printf '%s\n' "${searchable_extensions[@]}" | grep -qx "$extension"; then
                grep ":TODO" "$file"
        fi
    fi
done
