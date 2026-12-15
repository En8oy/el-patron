#!/bin/sh
# Run: sh .githooks/commit-msg.test.sh
hook="$(dirname "$0")/commit-msg"
file=$(mktemp)
failures=0
check() { # expected description message
  printf '%b' "$3" > "$file"
  if sh "$hook" "$file" 2>/dev/null; then actual=accept; else actual=reject; fi
  if [ "$actual" = "$1" ]; then echo "ok   $2"; else echo "FAIL $2"; failures=$((failures + 1)); fi
}
check accept 'docs without a body'        'docs: add the design\n'
check accept 'feat with a body'           'feat(alert): cover every monitor\n\nOne process per monitor.\n'
check accept 'breaking change'            'refactor(sync)!: rename the id field\n'
check accept 'git merge message'          'Merge branch '"'main'"'\n'
check reject 'no type'                    'cover every monitor\n'
check reject 'unknown type'               'feature: cover every monitor\n'
check reject 'uppercase scope'            'docs(Alert): describe it\n'
check reject 'missing space'              'docs:describe it\n'
check reject 'trailing period'            'docs: describe it.\n'
check reject 'no blank line before body'  'docs: describe it\nmore text\n'
check reject 'feat without a body'        'feat: cover every monitor\n'
check reject 'feat with only a trailer'   'feat: cover it\n\nCo-Authored-By: A <a@example.com>\n'
check reject 'subject over 72 characters' "docs: $(printf '%070d' 0)\n"
rm -f "$file"
[ "$failures" -eq 0 ]
