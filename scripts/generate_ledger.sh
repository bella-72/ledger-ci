#!/usr/bin/env bash

set -o pipefail

MAINTAINER_ID="241008526"
HIGH_VALUE_LIMIT=800
TARGET_DIR="${1:-batches}"

if [[ ! -d "$TARGET_DIR" ]]; then
  printf 'ERROR: Directory not found: %s\n' "$TARGET_DIR" >&2
  exit 1
fi

csv_files=()
while IFS= read -r -d '' file; do
  csv_files+=("$file")
done < <(find "$TARGET_DIR" -maxdepth 1 -type f -name '*.csv' -print0 | sort -z)

if (( ${#csv_files[@]} == 0)); then
  printf 'ERROR: No CSV files found in: %s\n' "$TARGET_DIR" >&2
  exit 1
fi

declare -A category_count=()
declare -A category_approved_count=()
declare -A category_approved_amount=()
declare -A category_issues=()

total_transactions=0
approved_volume=0
flagged_transactions=0
declined_transactions=0
high_value_transactions=0

for csv_file in "${csv_files[@]}"; do
  if [[ ! -s "$csv_file" ]]; then
    printf 'ERROR: CSV file is empty: %s\n' "$csv_file" >&2
    exit 1
  fi

  line_number=0
  while IFS= read -r line || [[ -n "$line" ]]; do
    ((line_number++))
    line=${line%$'\r'}

    field_count=$(awk -F',' '{print NF}' <<< "$line")
    if (( field_count != 4 )); then
      printf 'ERROR: %s line %d must contain exactly four columns\n' "$csv_file" "$line_number" >&2
      exit 1
    fi

    IFS=',' read -r tx_id category status amount extra <<< "$line"
    if [[ -z "$tx_id" || -z "$category" ]]; then
      printf 'ERROR: %s line %d has an empty transaction ID or category\n' "$csv_file" "$line_number" >&2
      exit 1
    fi
    if [[ "$status" != "APPROVED" && "$status" != "DECLINED" && "$status" != "FLAGGED" ]]; then
      printf 'ERROR: %s line %d has invalid status: %s\n' "$csv_file" "$line_number" "$status" >&2
      exit 1
    fi
    if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( 10#$amount <= 0 )) 2>/dev/null; then
      printf 'ERROR: %s line %d has invalid positive amount: %s\n' "$csv_file" "$line_number" "$amount" >&2
      exit 1
    fi
    amount_value=$((10#$amount))

    ((total_transactions++))
    (( category_count["$category"]++ ))

    if [[ "$status" == "APPROVED" ]]; then
      ((approved_volume += amount_value))
      (( category_approved_count["$category"]++ ))
      (( category_approved_amount["$category"] += amount_value ))
    elif [[ "$status" == "FLAGGED" ]]; then
      ((flagged_transactions++))
      (( category_issues["$category"]++ ))
    elif [[ "$status" == "DECLINED" ]]; then
      ((declined_transactions++))
      (( category_issues["$category"]++ ))
    fi

    if (( amount_value > HIGH_VALUE_LIMIT )); then
      ((high_value_transactions++))
    fi
  done < "$csv_file"
done

printf 'Payment Ledger Report\n'
printf 'Maintainer ID: %s\n' "$MAINTAINER_ID"
printf 'High-value limit: %d\n' "$HIGH_VALUE_LIMIT"
printf 'Total transactions: %d\n' "$total_transactions"
printf 'Approved volume: %d\n' "$approved_volume"
printf 'Flagged transactions: %d\n' "$flagged_transactions"
printf 'Declined transactions: %d\n' "$declined_transactions"
printf 'High-value transactions: %d\n' "$high_value_transactions"

while IFS= read -r category; do
  [[ -z "$category" ]] && continue
  count=${category_count["$category"]:-0}
  approved_count=${category_approved_count["$category"]:-0}
  approved_amount=${category_approved_amount["$category"]:-0}
  issues=${category_issues["$category"]:-0}
  if (( issues > 0 )) || (( count != approved_count )); then
    category_status="REVIEW"
  else
    category_status="CLEAR"
  fi
  printf 'Category: %s | Transactions: %d | Approved: %d | Issues: %d | %s\n' \
    "$category" "$count" "$approved_amount" "$issues" "$category_status"
done < <(printf '%s\n' "${!category_count[@]}" | sort)

CARD_NUMBER=4111-2222-3333-4444
