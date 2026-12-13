# run-migrations.sh - Run pending migration scripts
#
# Migrations live in .data/lyne-cli/migrations/ as numbered shell scripts.
# Each migration runs only once. Completed migrations are tracked in
# a local file that is not managed by git.
#
# Usage: source this file (expects $DOTS_DIR to be set)

# What migrations may call, from the files on disk: lyne update runs this
# after the pull, in a lyne that loaded its libs before it (maybe a version
# without them). lyne_pkg_install and friends (pkg.sh) need lyne_state_file
# (state.sh) for the AUR helper
source "$DOTS_DIR/.data/lyne-cli/lib/state.sh"
source "$DOTS_DIR/.data/lyne-cli/lib/pkg.sh"

local MIGRATIONS_DIR="$DOTS_DIR/.data/lyne-cli/migrations"
local DONE_FILE="$HOME/.local/share/lyne/migrations-done"

# Ensure tracking directory exists
mkdir -p "$(dirname "$DONE_FILE")"
touch "$DONE_FILE"

# Find and run pending migrations in order
local has_pending=false

for migration in "$MIGRATIONS_DIR"/*.sh; do
    [[ -f "$migration" ]] || continue
    local name="$(basename "$migration")"

    # Skip if already executed
    if grep -qxF "$name" "$DONE_FILE" 2>/dev/null; then
        continue
    fi

    has_pending=true
    echo "   -> Running migration: $name"

    # In a subshell: an `exit`, a `cd` or the variables and functions of one
    # migration stay in it (sourced, so `local` and `return` still work)
    if (source "$migration"); then
        echo "$name" >> "$DONE_FILE"
    else
        echo "lyne migrate: migration '$name' failed, stopping"
        return 1
    fi
done

if [[ "$has_pending" = false ]]; then
    echo "   No pending migrations"
fi

# The check above leaves a non-zero status when migrations ran
return 0
