# toDoIt

A simple, lightweight bash tool to find all `:TODO` comments in your project.
A new update is to only show priority based todo ':TODO-3' is defualt level

## Features

- Recursively searches directories (max 5 levels deep by default)
- Respects `.todoignore` or falls back to `.gitignore`
- Clean, formatted output with line numbers
- Optional context lines for more detail
- Color-coded output for better readability
- Simple flag-based interface for easy expansion

## Installation

```bash
chmod +x toDoIt.sh
```

## Usage

### Basic search
```bash
./toDoIt.sh
```

### Priority seearching
```bash
./toDoIt.sh -p 2 # only show show the top 2 most priority tasks
```
```
#TEST for priority
# :TODO-2 this is is a test to show a high priority level  
```
```
#TEST for priority
# :TODO-6 this is is a test to show a lwo priority level  
```
# :TODO update search term inREAD me multiple times

### Show context lines after each TODO
```bash
./toDoIt.sh -L 2    # Shows 2 lines after each TODO
```

### Deep search (no depth limit)
```bash
./toDoIt.sh -d
```

### Combined options
```bash
./toDoIt.sh -d -L 1    # Deep search with 1 line of context
```

### Help
```bash
./toDoIt.sh -h
```

## Output Format

```
========================================
./src/components/Button.js
========================================
TODO #1 - line: 42
// :TODO add input validation

TODO #2 - line: 67
// :TODO implement error handling

========================================
```

## Ignore Files

The tool respects ignore patterns to skip unnecessary files:

1. If `.todoignore` exists, it uses that
2. Otherwise, it falls back to `.gitignore`
3. Always ignores `.git` directory

### Example `.todoignore`

```
# Dependencies
node_modules/
vendor/

# Build outputs
dist/
build/
*.min.js

# Logs
*.log
logs/
```

## Supported File Extensions

txt, js, ts, tsx, jsx, md, py, css, html, php, sh, bash, c, cpp, h, go, rs, java, rb, yml, yaml, json, xml

## TODO Format

Mark your todos with `:TODO` anywhere in your code (legacy, colon-prefixed):

```javascript
// :TODO implement feature X
function myFunction() {
    // :TODO add error handling
}
```

```python
# :TODO refactor this function
def process_data():
    pass
```

Colon-suffixed markers are also supported, e.g. for projects (like noteIt)
that use `TODO-N:` as their convention:

```markdown
TODO-1: highest priority item
TODO-3: lower priority item
TODO: unranked, defaults to priority 3
```

Both styles can be mixed in the same project — priority is read from
whichever form is present on the line (`:TODO-N` or `TODO-N:`).

### Checkbox-prefixed markers (completion state)

Colon-suffixed markers can also be written as a GFM checkbox, with the marker
as the checkbox's leading content:

```markdown
- [ ] TODO-2: not done yet, still reported
- [x] TODO-1: done — ticking the box retires this from future scans
```

Ticking the checkbox (`[x]` or `[X]`) means "resolved" — toDoIt stops
reporting that line entirely. This only applies to the checkbox's own line;
a `TODO-N:` marker inside plain prose or another task's description (not
leading its own checkbox/line) is never matched at all, ticked or not.

Bare markers (no checkbox) keep working exactly as before — there's no
completion state for those, resolving one means deleting the line.

## Flags & Options

| Flag | Description |
|------|-------------|
| `-L <number>` | Show N lines after each TODO for context |
| `-d` | Deep search (unlimited depth, default is 5 levels) |
| `-h` | Show help message |

## Future Enhancements

- Priority levels (e.g., `:TODO:HIGH`, `:TODO:LOW`)
- Output to file (e.g., `-o todos.txt`)
- JSON output format for integration with other tools
- Filtering by file type
- Custom TODO patterns

## License

Free to use and modify!
