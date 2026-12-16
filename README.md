# Payment Ledger CI

Automated Bash and GitHub Actions CI pipeline for validating and reporting university payment ledger CSV data.

## Overview

This repository validates transaction batches, scans scripts and batches for forbidden secret patterns, generates a payment ledger report, and demonstrates CI/CD with Pull Requests and branch protection.

## Personal configuration

- University Student ID: `241008526`
- GitHub username: `bella-72`
- Repository name: `ledger-ci-241008526`
- Maintainer ID: `241008526`
- Last digit: `6`
- High-value limit: `800` (`500 + 6 * 50`)

## Objectives

- Process CSV transaction batches safely with Bash.
- Validate structure, script hygiene, secrets, CSV records, and report output.
- Run the quality gate in GitHub Actions.
- Publish a report as a step summary and artifact.
- Demonstrate failing and passing CI through two Pull Requests.

## Technologies

- Bash
- CSV
- Git and GitHub
- GitHub Actions
- YAML
- Linux `grep`, `diff`, `find`, `sort`, and `awk`

## Repository structure

```text
ledger-ci-241008526/
├── .gitignore
├── .github/
│   └── workflows/
│       └── ci.yml
├── batches/
│   ├── batch1.csv
│   └── batch2.csv
├── scripts/
│   ├── generate_ledger.sh
│   └── check_ledger.sh
├── tests/
│   ├── sample_batches/
│   │   └── sample.csv
│   └── expected_output.txt
└── README.md
```

## CSV format

```text
TX_ID,CATEGORY,STATUS,AMOUNT
```

Valid statuses are `APPROVED`, `DECLINED`, and `FLAGGED`. Amounts must contain only positive decimal digits.

## Execute the scripts

```bash
chmod +x scripts/generate_ledger.sh scripts/check_ledger.sh
./scripts/generate_ledger.sh batches
./scripts/check_ledger.sh
diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt
```

- `generate_ledger.sh` accepts a CSV directory as its first argument and defaults to `batches`.
- `check_ledger.sh` runs all five quality-gate phases and exits `0` only when every phase passes.

## Quality-gate phases

1. **Structure:** verifies required directories and the expected output file.
2. **Script hygiene:** checks Bash shebangs, executable permissions, and `bash -n` syntax.
3. **Secret scanning:** recursively searches batch and script files for `CARD_NUMBER=`, `CVV=`, and `SECRET_KEY=`.
4. **CSV validation:** rejects empty files, wrong column counts, empty IDs/categories, invalid statuses, extra columns, and non-positive or non-numeric amounts.
5. **Functional test:** compares the sample batch report with `tests/expected_output.txt` using `diff -u`.

## GitHub Actions workflow

The workflow in `.github/workflows/ci.yml` is named **Payment Ledger CI**. It runs on pushes to `main` and pull requests targeting `main`. The job ID is exactly `ledger-ci-gate`.

Stages:

1. Run `scripts/check_ledger.sh`.
2. Generate `REPORT.md` from production batches as Markdown, display it in the job log, and append it to `$GITHUB_STEP_SUMMARY`.
3. Upload `REPORT.md` as artifact `payment-ledger-report`.

The workflow grants only `contents: read`, checks out the repository with `actions/checkout@v4`, and ensures the shell scripts are executable before running the gate. A failed gate stops the job before report generation or artifact upload.

## Local testing

Run these commands from the repository root:

```bash
bash -n scripts/generate_ledger.sh scripts/check_ledger.sh
test -x scripts/generate_ledger.sh && test -x scripts/check_ledger.sh
./scripts/check_ledger.sh
./scripts/generate_ledger.sh batches
diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt
```

The clean sample report should match exactly. The quality gate should print `RESULT: ALL CHECKS PASSED!`.

## Git and Pull Request workflow

```bash
git clone https://github.com/bella-72/ledger-ci-241008526.git
cd ledger-ci-241008526
git switch main
git pull --ff-only origin main
```

Create the pipeline branch and push it:

```bash
git switch -c feature/build-pipeline
git add .github/workflows/ci.yml scripts README.md tests batches
git commit -m "feat: complete payment ledger CI pipeline"
git push -u origin feature/build-pipeline
```

Open a Pull Request in GitHub with base `main` and compare `feature/build-pipeline`. Wait for the `ledger-ci-gate` check to pass and merge only after the ruleset allows it.

For the second demonstration PR, branch from the updated `main` as `feature/test-ci-gate`. First commit a controlled invalid CSV row and a forbidden `CARD_NUMBER=` pattern; verify the workflow fails. Then remove those test defects, add `TX2006,software,APPROVED,990`, commit and push the fix, and verify the same PR becomes green. Keep both commits visible in PR history and merge only after the required check passes. Never merge the intentionally failing state into `main`.

## Branch protection / Ruleset

In GitHub, open **Settings > Rules > Rulesets > New ruleset**:

1. Name: `Protect Main`.
2. Enforcement status: `Active`.
3. Target: `Default branch`.
4. Enable **Require a pull request before merging**.
5. Set required approvals to `0`.
6. Enable **Require status checks to pass**.
7. Enable **Require branches to be up to date**.
8. Search for and add `ledger-ci-gate`.
9. Save the ruleset.

If GitHub cannot find `ledger-ci-gate`, ensure the workflow has run successfully at least once. Push or merge PR #1, then open the ruleset page again and select the status check.

Do not claim that branch protection is configured until it has been verified in the GitHub repository settings.

## Two-PR demonstration

### PR #1: working pipeline

Create `feature/build-pipeline` from `main`, include the production and test fixtures, scripts, workflow, and README, push it, open the PR, wait for `ledger-ci-gate`, and merge it.

### PR #2: failure, then recovery

Create `feature/test-ci-gate`:

```bash
git switch main
git pull origin main
git switch -c feature/test-ci-gate
```

Add an intentional secret and malformed CSV row:

```bash
printf '\nCARD_NUMBER=4111-2222-3333-4444\n' >> scripts/generate_ledger.sh
printf 'TX9999,travel,INVALID_STATUS,NOT_A_NUM\n' >> batches/batch2.csv
git add scripts/generate_ledger.sh batches/batch2.csv
git commit -m "test: introduce failing ledger quality gate"
git push -u origin feature/test-ci-gate
```

Open PR #2, verify that `ledger-ci-gate` fails and merge is blocked.

Remove the intentional defects and add the approved row:

```bash
sed -i '/CARD_NUMBER=4111-2222-3333-4444/d' scripts/generate_ledger.sh
sed -i '/TX9999,travel,INVALID_STATUS,NOT_A_NUM/d' batches/batch2.csv
printf 'TX2006,software,APPROVED,990\n' >> batches/batch2.csv
git add scripts/generate_ledger.sh batches/batch2.csv
git commit -m "fix: remove defects and add TX2006"
git push
```

Wait for the new commit to make the same PR green, verify the merge is no longer blocked, and merge it. The failing commit must remain in PR #2 history.

Never leave `CARD_NUMBER=4111-2222-3333-4444` or `TX9999,travel,INVALID_STATUS,NOT_A_NUM` on `main`.

## Demonstration viva guide

### CI, ledger, Git, and Bash

**1. What does CI mean? / CI يعني إيه؟**
- CI means Continuous Integration: automatic verification whenever code is pushed or a Pull Request is opened.

**2. What is a Payment Ledger? / Payment Ledger ده إيه؟**
- It is a transaction record used to calculate totals and identify approved, flagged, declined, and high-value entries.

**3. What do Git and GitHub do? / Git وGitHub بيعملوا إيه؟**
- Git tracks local history and branches. GitHub hosts repositories and runs collaboration features and Actions.

**4. What does a Bash script do? / Bash script بيعمل إيه؟**
- It is a sequence of shell commands that can validate files and produce reports automatically.

**5. How does CSV processing work? / CSV processing بيشتغل ازاي؟**
- Bash reads each line, separates fields on commas, validates fields, and stores counts in variables or arrays.

**6. What is the purpose of `$1`?**
- `$1` is the first command-line argument, used here as the target CSV directory.

**7. Why does the script default to `batches`?**
- `${1:-batches}` uses `batches` when no argument is supplied.

**8. What is an indexed array? / المصفوفة العادية؟**
- `csv_files=()` is an indexed array addressed by numeric positions. `"${csv_files[@]}"` expands every element safely.

**9. What is an associative array? / المصفوفة التجميعية؟**
- `declare -A category_count` stores values by string keys such as `electronics`, `travel`, or `food`.

**10. Why are associative arrays initialized?**
- Declaring and initializing them prevents missing-key values and makes category grouping predictable.

**11. What does `IFS=',' read -r tx_id category status amount extra` do?**
- It splits one CSV row into four or more variables using a comma delimiter.

**12. What does `-r` do in `read`?**
- It prevents backslashes from being interpreted as escape characters.

**13. Why quote Bash variables?**
- Quoting prevents spaces or special characters from being split or expanded unexpectedly.

**14. What does `set -o pipefail` do?**
- It makes a pipeline fail if any command in it fails instead of only the final command.

**15. What is `(( ))` used for?**
- It performs arithmetic operations such as incrementing counters and comparing numeric values.

**16. Why use `sort` for categories?**
- It makes category output alphabetical and deterministic.

**17. What do `APPROVED`, `FLAGGED`, and `DECLINED` mean?**
- Approved contributes to approved volume, flagged and declined increment issue counts, and declined/flagged categories can trigger `REVIEW`.

**18. What makes a transaction high value?**
- The amount is strictly greater than `800`.

**19. What does `grep -rnE` do?**
- It recursively scans text (`-r`), prints names and line numbers (`-n`), and interprets extended regular expressions (`-E`).

**20. Why must grep no-match be handled?**
- Grep returns exit status `1` when it finds nothing. `|| true` prevents that expected status from failing the gate.

**21. What does `diff -u` do?**
- It compares generated and expected reports and prints readable unified differences.

**22. What does `<(...)` do?**
- Process substitution creates a temporary stream for a command's output, allowing `diff` to compare it like a file.

**23. What exit codes does Bash use?**
- `0` means success and nonzero means failure. The quality gate uses `1` for failures.

**24. What does `check_structure` verify?**
- It verifies required directories and `tests/expected_output.txt`.

**25. What does `check_scripts` verify?**
- It validates shebang, executable permission, and Bash syntax.

**26. What does `check_secrets` verify?**
- It searches batch and script files for the three forbidden secret assignments.

**27. What does `check_batches` verify?**
- It validates file size, four columns, names, status, extra fields, and positive integer amounts.

**28. What does `check_functional_test` verify?**
- It verifies exact byte-for-byte report output for the sample batch.

**29. What does `global failures=0` do?**
- It keeps one shared failure count available to every quality-gate function.

**30. What does `GITHUB_STEP_SUMMARY` do?**
- It identifies a Markdown file whose content GitHub displays on the workflow run summary page.

**31. What does the artifact upload action do?**
- `actions/upload-artifact@v4` stores `REPORT.md` for later download from the workflow run.

**32. What triggers this workflow?**
- Pushes to `main` and Pull Requests whose base branch is `main`.

**33. Why is the exact job ID important?**
- It is the status check name configured in branch protection as `ledger-ci-gate`.

**34. What is a GitHub Branch Ruleset?**
- Repository configuration that automatically enforces merge, approval, status-check, and branch-update requirements.

**35. What is a required status check?**
- A GitHub check that must pass before a branch can merge.

**36. Why require branches to be up to date?**
- It ensures the PR includes the latest `main` changes before merging.

**37. Why are two Pull Requests required?**
- PR #1 establishes the working pipeline; PR #2 proves that the gate detects failures and later passes after a fix.

**38. Why must PR #2 keep the failing commit?**
- Keeping it demonstrates the failed CI run and avoids falsely hiding evidence by rewriting history.

**39. Why are intent commits not squashed?**
- Squashing could remove visible proof of the failure and is not appropriate for this assignment demonstration.

**40. Why is the workflow run required to register a status check?**
- GitHub sometimes needs one completed workflow execution before it can list the exact check name in ruleset settings.

**41. What happens if a script has no shebang?**
- Script hygiene fails because GitHub Actions cannot identify the intended Bash interpreter reliably.

**42. Why must scripts be executable?**
- Direct execution with `./script` requires the executable permission bit.

**43. What happens after `git switch -c feature/test-ci-gate`?**
- Git creates and selects a local branch based on the currently checked-out branch.

**44. What does `git push -u origin branch-name` do?**
- It sends the branch to GitHub and sets its upstream tracking relationship.

**45. What does merging a PR do?**
- It applies the approved PR commits to the target branch and records merge history.
