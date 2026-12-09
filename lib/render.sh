# shellcheck shell=bash
# Shared helpers for ptpl prompt rendering.

PTP_VERSION="0.2.0"
PTP_STRICT="${PTP_STRICT:-0}"
PTP_MISSING=""

ptpl_version() {
  printf '%s\n' "$PTP_VERSION"
}

ptpl_usage() {
  cat <<'EOF'
Usage: ptpl [options] FILE

Render ${NAME} and $NAME placeholders from the environment.

Options:
  -e, --env-file FILE   Load KEY=VALUE defaults before rendering
  -o, --output FILE     Write to FILE instead of stdout
      --strict          Fail when a placeholder is missing
  -h, --help            Show this help
  -v, --version         Show the version

Examples:
  ptpl -e examples/defaults.env examples/cron.prompt
  ptpl --strict -o out.txt template.prompt
EOF
}

ptpl_die() {
  printf 'ptpl: %s\n' "$*" >&2
  return 1
}

ptpl_load_env_file() {
  local file=$1 line key value
  if [[ ! -f $file ]]; then
    ptpl_die "env file not found: $file"
    return 1
  fi
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line#"${line%%[![:space:]]*}"}
    line=${line%"${line##*[![:space:]]}"}
    [[ -z $line || $line == '#'* ]] && continue
    if [[ $line != *=* ]]; then
      ptpl_die "invalid env line: $line"
      return 1
    fi
    key=${line%%=*}
    value=${line#*=}
    key=${key%"${key##*[![:space:]]}"}
    key=${key#"${key%%[![:space:]]*}"}
    if [[ ! $key =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
      ptpl_die "invalid env key: $key"
      return 1
    fi
    case $value in
      '"'*'"') value=${value:1:${#value}-2} ;;
      "'"*"'") value=${value:1:${#value}-2} ;;
    esac
    export "$key=$value"
  done < "$file"
}

ptpl_append_var() {
  local name=$1
  if [[ -v "$name" ]]; then
    PTP_RENDERED+="${!name}"
    return 0
  fi
  if [[ $PTP_STRICT -eq 1 ]]; then
    PTP_MISSING=$name
    return 1
  fi
  return 0
}

ptpl_render_line() {
  local line=$1
  local i=0 n=${#line} ch var j
  PTP_RENDERED=""
  while (( i < n )); do
    ch=${line:i:1}
    if [[ $ch == '$' ]]; then
      if (( i + 1 < n )) && [[ ${line:i+1:1} == '{' ]]; then
        j=$((i + 2))
        while (( j < n )) && [[ ${line:j:1} != '}' ]]; do
          j=$((j + 1))
        done
        if (( j < n )); then
          var=${line:i+2:j-i-2}
          if [[ $var =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
            if ! ptpl_append_var "$var"; then
              return 1
            fi
            i=$((j + 1))
            continue
          fi
        fi
      elif (( i + 1 < n )) && [[ ${line:i+1:1} =~ [A-Za-z_] ]]; then
        j=$((i + 1))
        while (( j < n )) && [[ ${line:j:1} =~ [A-Za-z0-9_] ]]; do
          j=$((j + 1))
        done
        var=${line:i+1:j-i-1}
        if ! ptpl_append_var "$var"; then
          return 1
        fi
        i=$j
        continue
      fi
    fi
    PTP_RENDERED+=$ch
    i=$((i + 1))
  done
  return 0
}

ptpl_render_file() {
  local input=$1 output=$2 strict=${3:-0}
  local line line_no=0 tmp
  PTP_STRICT=$strict
  if [[ ! -f $input ]]; then
    ptpl_die "input not found: $input"
    return 1
  fi
  tmp=$(mktemp "${TMPDIR:-/tmp}/ptpl.XXXXXX") || return 1
  : > "$tmp"
  while IFS= read -r line || [[ -n $line ]]; do
    line_no=$((line_no + 1))
    if ! ptpl_render_line "$line"; then
      printf 'ptpl: missing variable %s at line %d\n' "$PTP_MISSING" "$line_no" >&2
      rm -f "$tmp"
      return 1
    fi
    printf '%s\n' "$PTP_RENDERED" >> "$tmp"
  done < "$input"
  if [[ $output == '-' ]]; then
    cat "$tmp"
    rm -f "$tmp"
  else
    mv "$tmp" "$output"
  fi
}
