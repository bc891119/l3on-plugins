#!/usr/bin/env bash
# Repo checks for l3on-plugins: official format, skill limits, links,
# versions, tests, script syntax, evals and the check.sh rows of
# .claude/rules/conventions.md. .githooks/pre-commit runs it on commit.
# No -e: keep going and report every failed check.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
cd "$ROOT" || exit 2
failed=0
pass() { echo "✓ $*"; }
fail() { echo "✗ $*"; failed=1; }

# Markdown files that ship or document the plugins; eval results are
# generated and CHANGELOG quotes old wording on purpose.
md_files() {
  find plugins README.md SECURITY.md -name '*.md' \
    -not -path '*/node_modules/*' -not -path '*/results/*' | sort
}

echo '== 官方格式（claude plugin validate）'
if command -v claude >/dev/null 2>&1; then
  for target in . plugins/*/; do
    if out="$(claude plugin validate "$target" 2>&1)"; then
      pass "validate ${target%/}"
    else
      fail "validate ${target%/}"
      echo "$out"
    fi
  done
else
  echo '  （沒有 claude CLI，略過）'
fi

echo '== skill 的 frontmatter 上限'
# https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices
for skill in plugins/*/skills/*/SKILL.md; do
  name="$(basename "$(dirname "$skill")")"
  ok=1
  [[ "$(wc -l <"$skill")" -lt 500 ]] || { fail "$name 超過 500 行"; ok=0; }
  declared="$(sed -n 's/^name: //p' "$skill")"
  [[ "$declared" = "$name" ]] || { fail "$name 的 name 與目錄名不同：$declared"; ok=0; }
  [[ "$declared" =~ ^[a-z0-9-]{1,64}$ ]] || { fail "$name 的 name 不合規則"; ok=0; }
  description="$(sed -n 's/^description: //p' "$skill")"
  [[ -n "$description" && "${#description}" -le 1024 ]] ||
    { fail "$name 的 description 是空的或超過 1024 字元"; ok=0; }
  [[ "$ok" -eq 1 ]] && pass "$name"
done

echo '== 連結與 reference 層數'
# Relative Markdown links must exist; reference files must not link to
# other local Markdown files (one level deep from SKILL.md).
missing=''
while read -r file; do
  dir="$(dirname "$file")"
  while read -r ref; do
    ref="${ref%%#*}"
    [[ -z "$ref" || "$ref" == http* || "$ref" == mailto:* ]] && continue
    [[ -e "$dir/$ref" ]] || missing+="$file → $ref"$'\n'
  done < <(grep -oE '\]\([^) ]+\)' "$file" | sed -E 's/^\]\(//; s/\)$//')
done < <(md_files)
if [[ -n "$missing" ]]; then fail "連結指向不存在的檔案："$'\n'"$missing"; else pass '相對連結都存在'; fi
nested="$(grep -lE '\]\([^)h#][^)]*\.md(#[^)]*)?\)' plugins/*/skills/*/reference/*.md 2>/dev/null)"
if [[ -n "$nested" ]]; then fail "reference 又連到其他 Markdown：$nested"; else pass 'reference 只有一層'; fi

echo '== 版本與 CHANGELOG'
for manifest in plugins/*/.claude-plugin/plugin.json; do
  plugin="$(basename "$(dirname "$(dirname "$manifest")")")"
  version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$manifest")"
  if grep -qE "^## $plugin $version - [0-9]{4}-[0-9]{2}-[0-9]{2}$" CHANGELOG.md; then
    pass "$plugin $version"
  else
    fail "CHANGELOG 沒有「## $plugin $version - <日期>」"
  fi
  git rev-parse -q --verify "refs/tags/$plugin--v$version" >/dev/null ||
    echo "  （$plugin--v$version 還沒有 tag：發版 commit 之後再打）"
done

echo '== 單元測試與腳本語法'
if python3 -m unittest discover -s plugins/dev-workflow/tests >/dev/null 2>&1; then
  pass 'dev-workflow 單元測試'
else
  fail 'dev-workflow 單元測試（python3 -m unittest discover -s plugins/dev-workflow/tests）'
fi
while read -r py; do
  python3 -c 'import ast,sys; ast.parse(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1])' "$py" 2>/dev/null ||
    fail "Python 語法：$py"
done < <(find plugins -name '*.py' -not -path '*/node_modules/*')
if command -v node >/dev/null 2>&1; then
  while read -r js; do
    node --check "$js" || fail "JavaScript 語法：$js"
  done < <(find plugins -name '*.mjs' -not -path '*/node_modules/*')
fi
pass '語法檢查跑完（失敗的會列在上面）'

echo '== evals'
for case_dir in plugins/*/evals/*/ plugins/*/evals-exec/*/; do
  [[ "$case_dir" == */results/ ]] && continue
  name="${case_dir#plugins/}"
  name="${name%/}"
  prompt="$case_dir/prompt.md"
  if [[ ! -s "$prompt" ]]; then fail "$name 沒有 prompt.md"; continue; fi
  # First non-blank line after the frontmatter.
  first="$(awk 'NR==1 && /^---$/ {fm=1; next} fm && /^---$/ {fm=0; next} !fm && NF {print; exit}' "$prompt")"
  if [[ "$first" =~ ^[[:space:]]*/ ]]; then
    fail "$name 的 prompt 以 / 開頭，會直接執行指令"
    continue
  fi
  bad=''
  for grader in "$case_dir"/graders/*.md; do
    [[ -e "$grader" ]] || { bad+=' 沒有 grader'; break; }
    sed -n '2,/^---$/p' "$grader" | grep -qE '^type: (llm|tool_used|regex)$' ||
      bad+=" $(basename "$grader")"
  done
  if [[ -n "$bad" ]]; then fail "$name 的 grader 缺 type 或 type 不認得：$bad"; else pass "$name"; fi
done

echo '== conventions.md 標 check.sh 的規則'
# 用詞表：first-column terms of rows whose last column is check.sh.
terms="$(sed -n '/^## 用詞/,/^## /p' .claude/rules/conventions.md |
  grep -E '\| *check\.sh *\|$' | cut -d'|' -f2 | grep -oE '`[^`]+`' | tr -d '`')"
while read -r term; do
  [[ -z "$term" ]] && continue
  # Drop inline code before matching: quoted old wording is allowed.
  hits="$(md_files | grep -v '/evals' | xargs sed -E 's/`[^`]*`//g' 2>/dev/null | grep -c -- "$term")"
  if [[ "$hits" -gt 0 ]]; then
    fail "用詞「$term」出現 $hits 次：$(md_files | grep -v '/evals' | xargs grep -l -- "$term" | tr '\n' ' ')"
  else
    pass "用詞「$term」"
  fi
done <<<"$terms"
# 腳本指令：any backticked call of a bundled script must be the full
# `python3|node ${CLAUDE_SKILL_DIR}/scripts/<name> ...` form, and in
# SKILL.md that form must be pre-approved in allowed-tools.
readonly SCRIPTS='(contrast\.py|export_logo\.py|screenshot\.mjs|axe\.mjs)'
short="$(grep -noE "\`[^\`]*$SCRIPTS [^\`]*\`" plugins/*/skills/*/SKILL.md plugins/*/skills/*/reference/*.md 2>/dev/null |
  grep -vE ':`(python3|node) \$\{CLAUDE_SKILL_DIR\}/scripts/')"
if [[ -n "$short" ]]; then fail "腳本指令不是完整寫法（reference 改指向 SKILL.md〈腳本〉）："$'\n'"$short"; else pass '腳本指令都是完整寫法'; fi
unapproved=''
for skill in plugins/*/skills/*/SKILL.md; do
  allowed="$(sed -n 's/^allowed-tools: //p' "$skill")"
  while read -r cmd; do
    [[ -z "$cmd" ]] && continue
    [[ "$allowed" == *"Bash($cmd *)"* ]] || unapproved+="$skill：$cmd"$'\n'
  done < <(grep -oE "(python3|node) \\\$\{CLAUDE_SKILL_DIR\}/scripts/$SCRIPTS" "$skill" | sort -u)
done
if [[ -n "$unapproved" ]]; then fail "SKILL.md 的指令沒有列在 allowed-tools："$'\n'"$unapproved"; else pass 'SKILL.md 的指令都在 allowed-tools'; fi

[[ "$failed" -eq 0 ]] && echo '全部通過'
exit "$failed"
