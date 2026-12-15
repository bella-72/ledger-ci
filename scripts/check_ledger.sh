#!/usr/bin/env bash

set -o pipefail

failures=0

check_structure() {
  local required_paths=(batches scripts tests/sample_batches tests/expected_output.txt)

  printf 'PHASE 1 - Structure\n'
  for path in "${required_paths[@]}"; do
    if [[ -e "$path" ]]; then
      printf 'PASS: Required path exists: %s\n' "$path"
    else
      printf 'FAIL: Missing required path: %s\n' "$path" >&2
      ((failures++))
    fi
  done
}

check_scripts() {
  local script
  local sh_files=("$@")

  printf 'PHASE 2 - Script Hygiene\n'
  if (( ${#sh_files[@]} == 0)); then
    printf 'FAIL: No Bash scripts found in scripts/\n' >&2
    ((failures++))
    return
  fi

  for script in "${sh_files[@]}"; do
    if [[ -x "$script" ]]; then
      printf 'PASS: Executable permission: %s\n' "$script"
    else
      printf 'FAIL: Not executable: %s\n' "$script" >&2
      ((failures++))
    fi

    if IFS= read -r first_line < "$script" && [[ "$first_line" =~ ^#!.*bash([[:space:]]|$) ]]; then
      printf 'PASS: Valid Bash shebang: %s\n' "$script"
    else
      printf 'FAIL: Invalid or missing Bash shebang: %s\n' "$script" >&2
      ((failures++))
    fi

    if bash -n "$script"; then
      printf 'PASS: bash -n succeeded: %s\n' "$script"
    else
      printf 'FAIL: bash -n found syntax errors: %s\n' "$script" >&2
      ((failures++))
    fi
  done
}

check_secrets() {
  local matches

  printf 'PHASE 3 - Secret Scanning\n'
  matches=$(grep -rnE 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches scripts --include='*.sh' --include='*.csv' 2>/dev/null || true)
  matches=$(printf '%s\n' "$matches" | grep -v 'scripts/check_ledger\.sh:' || true)

  if [[ -n "$matches" ]]; then
    printf 'FAIL: Secret pattern detected:\n%s\n' "$matches" >&2
    ((failures++))
  else
    printf 'PASS: No forbidden secret patterns found\n'
  fi
}

check_batches() {
  local csv_file
  local line_number
  local line
  local tx_id category status amount
  local csv_files=(batches/*.csv)

  printf 'PHASE 4 - CSV Validation\n'
  if [[ ! -e "${csv_files[0]}" ]]; then
    printf 'FAIL: No batch CSV files found\n' >&2
    ((failures++))
    return
  fi

  for csv_file in "${csv_files[@]}"; do
    if [[ ! -s "$csv_file" ]]; then
      printf 'FAIL: Empty CSV file: %s\n' "$csv_file" >&2
      ((failures++))
      continue
    fi

    line_number=0
    while IFS= read -r line || [[ -n "$line" ]]; do
      line=${line//$'\r'/}
      ((line_number++))
      IFS=',' read -r tx_id category status amount extra <<< "$line"

      if [[ $(awk -F',' '{print NF}' <<< "$line") -ne 4 ]] || [[ -n "$extra" ]]; then
        printf 'FAIL: %s line %d must contain exactly four columns\n' "$csv_file" "$line_number" >&2
        ((failures++))
        continue
      fi
      if [[ -z "$tx_id" || -z "$category" ]]; then
        printf 'FAIL: %s line %d has an empty transaction ID or category\n' "$csv_file" "$line_number" >&2
        ((failures++))
      fi
      if [[ "$status" != "APPROVED" && "$status" != "DECLINED" && "$status" != "FLAGGED" ]]; then
        printf 'FAIL: %s line %d has invalid status: %s\n' "$csv_file" "$line_number" "$status" >&2
        ((failures++))
      fi
      if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( 10#$amount <= 0 )) 2>/dev/null; then
        printf 'FAIL: %s line %d has invalid positive amount: %s\n' "$csv_file" "$line_number" "$amount" >&2
        ((failures++))
      fi
    done < "$csv_file"
  done
}

check_functional_test() {
  printf 'PHASE 5 - Functional Test\n'
  if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    printf 'PASS: Generated sample report matches expected output\n'
  else
    printf 'FAIL: Generated sample report differs from expected output\n' >&2
    ((failures++))
  fi
}

check_structure

script_array=()
while IFS= read -r -d '' script; do
  script_array+=("$script")
done < <(find scripts -maxdepth 1 -type f -name '*.sh' -print0 2>/dev/null | sort -z)
check_scripts "${script_array[@]}"

check_secrets
check_batches
check_functional_test

if (( failures == 0)); then
  printf 'RESULT: ALL CHECKS PASSED!\n'
  exit 0
else
  printf 'RESULT: %d CHECK(S) FAILED!\n' "$failures" >&2
  exit 1
fi
