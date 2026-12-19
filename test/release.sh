#!/bin/sh
# Tests for scripts/release.sh in throwaway git repos with stubbed gh, brew, curl, shellcheck
# and local bare repositories as origin: no network. Run: sh test/release.sh
here=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=$T/gitconfig GIT_CONFIG_NOSYSTEM=1
printf '[user]\n\tname = Test\n\temail = dev@users.noreply.example.com\n[init]\n\tdefaultBranch = main\n[commit]\n\tgpgsign = false\n[tag]\n\tgpgsign = false\n' > "$GIT_CONFIG_GLOBAL"

mkdir "$T/stubs"
cat > "$T/stubs/shellcheck" <<'EOF'
#!/bin/sh
echo "shellcheck $*" >> "$STUBLOG"
exit "${STUB_SC:-0}"
EOF
cat > "$T/stubs/gh" <<'EOF'
#!/bin/sh
echo "gh $*" >> "$STUBLOG"
if [ "${1-}" = release ] && [ "${2-}" = create ] && [ -f "${4-}" ]; then
  tar -tzf "$4" > "$STUBLOG.tar"
fi
prev=
for a in "$@"; do [ "$prev" != --notes-file ] || cp "$a" "$STUBLOG.notes"; prev=$a; done
EOF
cat > "$T/stubs/brew" <<'EOF'
#!/bin/sh
echo "brew $*" >> "$STUBLOG"
echo "stub-brew-$1-output"
EOF
cat > "$T/stubs/curl" <<'EOF'
#!/bin/sh
echo "curl $*" >> "$STUBLOG"
while [ $# -gt 0 ]; do [ "$1" = -o ] && out=$2; shift; done
printf 'tarball' > "$out"
EOF
chmod +x "$T/stubs/shellcheck" "$T/stubs/gh" "$T/stubs/brew" "$T/stubs/curl"
export STUBLOG=$T/stublog
PATH=$T/stubs:$PATH
if command -v shasum >/dev/null 2>&1; then SHA=$(printf 'tarball' | shasum -a 256 | cut -d' ' -f1)
else SHA=$(printf 'tarball' | sha256sum | cut -d' ' -f1)
fi

pass=0 fail=0
eq() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  want: %s\n  got:  %s\n' "$1" "$2" "$3"; fi; }

# mk: fresh origin + work repo ($W) at version 0.1.3 and a tap ($T/homebrew-tap) with its origin
mk() {
  rm -rf "$T/env" "$STUBLOG.tar" "$STUBLOG.notes"; mkdir -p "$T/env"; E=$T/env; W=$E/repo; : > "$STUBLOG"
  git init -q --bare "$E/origin.git"; git init -q --bare "$E/tap-origin.git"
  git clone -q "$E/origin.git" "$W" 2>/dev/null; git clone -q "$E/tap-origin.git" "$E/homebrew-tap" 2>/dev/null
  mkdir -p "$W/scripts" "$W/runtime" "$W/test" "$W/Formula"
  cp "$here/scripts/release.sh" "$W/scripts/release.sh"
  printf 'AGYX_VERSION=0.1.3 # x\n' > "$W/runtime/sync.sh"
  printf 'exit 0\n' > "$W/test/run.sh"
  printf '# Changelog\n\n## 0.2.0-beta.2\n\n- beta two\n\n## 0.2.0-beta.1\n\n- beta one\n\n## 0.1.3\n\n- notes for 0.1.3\n- second line\n\n## 0.1.2\n\n- old notes\n' > "$W/CHANGELOG.md"
  printf 'class Agyx < Formula\n  url "https://github.com/iamdin/agyx/releases/download/v0.1.3/agyx-0.1.3.tar.gz"\n  # PLACEHOLDER: fill in\n  sha256 "0000000000000000000000000000000000000000000000000000000000000000"\nend\n' > "$W/Formula/agyx.rb"
  git -C "$W" add -A; git -C "$W" commit -q -m first; git -C "$W" tag v0.1.2; git -C "$W" push -q origin main --tags 2>/dev/null
  echo x > "$W/more"; git -C "$W" add more; git -C "$W" commit -q -m second; git -C "$W" push -q origin main
  echo y > "$E/homebrew-tap/README"; git -C "$E/homebrew-tap" add README; git -C "$E/homebrew-tap" commit -q -m init; git -C "$E/homebrew-tap" push -q origin main 2>/dev/null
  TAPHEAD=$(git -C "$E/homebrew-tap" rev-parse HEAD); ORIGHEAD=$(git -C "$E/origin.git" rev-parse main)
}
rel() { (cd "$W" && sh scripts/release.sh "$@" >"$T/out" 2>&1 </dev/null); }
untouched() { # nothing pushed, published or written to the tap (origin main moves only where a test pushes itself)
  [ -z "$(git -C "$E/origin.git" tag -l 'v0.1.3' 'v0.2.0-beta.*')" ] && [ "$(git -C "$E/tap-origin.git" rev-parse main)" = "$TAPHEAD" ] \
    && ! grep -q '^gh\|^brew\|^curl' "$STUBLOG" && echo untouched || echo CHANGED
}
refuses() { # name args...: exits 1, says Refusing, changes nothing
  _n=$1; shift; rel "$@"; _rc=$?
  eq "$_n" "1,refused,untouched" "$_rc,$(grep -q '^Refusing to release' "$T/out" && echo refused),$(untouched)"
}

# bad arguments
mk
rel; eq args-none "2" "$?"
rel 1.2; eq args-bad-version "2" "$?"
rel --bogus 0.1.3; eq args-bad-flag "2" "$?"
rel 0.1.3 0.1.4; eq args-two-versions "2" "$?"

# dry run: passes every check, prints every command, changes nothing, never asks
mk; rel --dry-run 0.1.3; rc=$?
eq dry-run-exit "0" "$rc"
eq dry-run-untouched "untouched,$ORIGHEAD,none" "$(untouched),$(git -C "$E/origin.git" rev-parse main),$(git -C "$W" tag -l v0.1.3 | grep . || echo none)"
eq dry-run-commands "1,1,1,1,1,1,1,1" "$(grep -c '+ git tag -a v0.1.3' "$T/out"),$(grep -c '+ git archive --format=tar.gz --prefix=agyx-0.1.3/ -o <tarball> v0.1.3$' "$T/out"),$(grep -c '+ gh release create v0.1.3 <tarball> --notes-file <CHANGELOG.md section>$' "$T/out"),$(grep -c '+ curl -fsSL -o <tarball> https://github.com/iamdin/agyx/releases/download/v0.1.3/agyx-0.1.3.tar.gz$' "$T/out"),$(grep -c 'push origin main v0.1.3' "$T/out"),$(grep -c 'brew audit --strict --online iamdin/tap/agyx' "$T/out"),$(grep -c "would ask 'Release 0.1.3? \[y/N\]'" "$T/out"),$(grep -c 'commit -q -m agyx 0.1.3' "$T/out")"
eq dry-run-changelog-checked "1" "$(grep -c "ok   CHANGELOG.md has notes under '## 0.1.3'" "$T/out")"
eq dry-run-ran-checks "1,1" "$(grep -c '^shellcheck ' "$STUBLOG"),$(grep -c 'ok   shellcheck' "$T/out")"
eq dry-run-no-install "0" "$(grep -c 'brew install' "$STUBLOG")"

# each failed check refuses and changes nothing
mk; git -C "$W" switch -q -c feature; refuses check-not-main 0.1.3
mk; printf 'other=1\n' > "$W/runtime/sync.sh"; git -C "$W" commit -q -am v; git -C "$W" push -q origin main; refuses check-agyx-version 0.1.3
mk; sed -i.bak 's|releases/download/v0.1.3/agyx-0.1.3|archive/0.1.3|' "$W/Formula/agyx.rb"; rm "$W/Formula/agyx.rb.bak"; git -C "$W" commit -q -am f; git -C "$W" push -q origin main; refuses check-formula-url 0.1.3
mk; git -C "$W" tag v0.1.3; refuses check-tag-exists 0.1.3
mk; printf 'exit 1\n' > "$W/test/run.sh"; git -C "$W" commit -q -am t; git -C "$W" push -q origin main; refuses check-tests-fail 0.1.3
mk; export STUB_SC=1; refuses check-shellcheck-fails 0.1.3; unset STUB_SC
mk; export AGYX_TAP_DIR=$E/nope; refuses check-tap-missing 0.1.3; unset AGYX_TAP_DIR
# missing or empty CHANGELOG.md section refuses, in the dry run too
mk; sed -i.bak '/^## 0.1.3$/,/^## 0.1.2$/{/^## 0.1.2$/!d;}' "$W/CHANGELOG.md"; rm "$W/CHANGELOG.md.bak"; git -C "$W" commit -q -am c; git -C "$W" push -q origin main; refuses check-changelog-missing 0.1.3
eq check-changelog-missing-msg "1" "$(grep -c "FAIL CHANGELOG.md has no notes under '## 0.1.3'" "$T/out")"
refuses check-changelog-missing-dry --dry-run 0.1.3
mk; sed -i.bak '/^- notes for 0.1.3$/d; /^- second line$/d' "$W/CHANGELOG.md"; rm "$W/CHANGELOG.md.bak"; git -C "$W" commit -q -am c; git -C "$W" push -q origin main; refuses check-changelog-empty 0.1.3
mk; rm "$W/CHANGELOG.md"; git -C "$W" commit -q -am c; git -C "$W" push -q origin main; refuses check-changelog-no-file 0.1.3
# non-code state is not checked: dirty tree, behind/ahead of origin, a foreign commit email, a dirty tap
mk; echo z >> "$W/more"; echo z > "$W/untracked"; echo z > "$E/homebrew-tap/dirty"
git -C "$W" -c user.email=me@example.com commit -q --allow-empty -m other
rel --dry-run 0.1.3; eq not-checked-dirty-foreign-email "0,0" "$?,$(grep -ci 'email\|clean' "$T/out")"
mk; git -C "$W" reset -q --hard HEAD~1; rel --dry-run 0.1.3; eq not-checked-behind-origin "0" "$?"

# real run: answering no cancels
mk; printf 'n\n' > "$E/ans"
(cd "$W" && AGYX_TTY=$E/ans sh scripts/release.sh 0.1.3 >"$T/out" 2>&1 </dev/null); rc=$?
eq real-no "1,cancelled,untouched" "$rc,$(grep -c 'Cancelled' "$T/out" | sed 's/1/cancelled/'),$(untouched)"
mk; : > "$E/ans"
(cd "$W" && AGYX_TTY=$E/ans sh scripts/release.sh 0.1.3 >"$T/out" 2>&1 </dev/null); rc=$?
eq real-eof "1,untouched" "$rc,$(untouched)"
# real run: yes tags, pushes, creates the release, writes the tap formula, audits
mk; printf 'y\n' > "$E/ans"
(cd "$W" && AGYX_TTY=$E/ans sh scripts/release.sh 0.1.3 >"$T/out" 2>&1 </dev/null); rc=$?
eq real-exit "0" "$rc"
eq real-tag-annotated "tag/tag" "$(git -C "$W" cat-file -t v0.1.3)/$(git -C "$E/origin.git" cat-file -t v0.1.3)"
eq real-main-pushed "$(git -C "$W" rev-parse main)" "$(git -C "$E/origin.git" rev-parse main)"
eq real-gh "1" "$(grep -Ec '^gh release create v0\.1\.3 .*/agyx-0\.1\.3\.tar\.gz --notes-file [^ ]*$' "$STUBLOG")"
eq real-notes "$(printf -- '- notes for 0.1.3\n- second line')" "$(cat "$STUBLOG.notes")"
eq real-notes-no-blank-ends "- notes for 0.1.3|- second line" "$(head -n 1 "$STUBLOG.notes")|$(tail -n 1 "$STUBLOG.notes")"
eq real-archive-contents "1" "$(grep -Fxc 'agyx-0.1.3/runtime/sync.sh' "$STUBLOG.tar")"
eq real-curl-url "curl -fsSL -o $(grep -o '[^ ]*src.tar.gz' "$STUBLOG") https://github.com/iamdin/agyx/releases/download/v0.1.3/agyx-0.1.3.tar.gz" "$(grep '^curl ' "$STUBLOG")"
eq real-brew "brew update --quiet|brew audit --strict --online iamdin/tap/agyx" "$(grep '^brew ' "$STUBLOG" | tr '\n' '|' | sed 's/|$//')"
eq real-brew-quiet "0,1" "$(grep -c stub-brew-update-output "$T/out"),$(grep -c stub-brew-audit-output "$T/out")"
eq real-tap-push-no-empty-arg "1" "$(grep -Ec 'homebrew-tap push origin$' "$T/out")"
eq real-tap-commit "agyx 0.1.3" "$(git -C "$E/tap-origin.git" log -1 --format=%s main)"
eq real-tap-formula-sha "1,1,0" "$(git -C "$E/tap-origin.git" show main:Formula/agyx.rb | grep -c 'url "https://github.com/iamdin/agyx/releases/download/v0.1.3/agyx-0.1.3.tar.gz"'),$(git -C "$E/tap-origin.git" show main:Formula/agyx.rb | grep -c "sha256 \"$SHA\""),$(git -C "$E/tap-origin.git" show main:Formula/agyx.rb | grep -c 'PLACEHOLDER\|0000000000')"
eq real-template-untouched "1" "$(grep -c '0000000000' "$W/Formula/agyx.rb")"
eq real-clean "" "$(git -C "$W" status --porcelain)"
# a failed audit is reported with a failing exit status after the release is done
mk; printf 'y\n' > "$E/ans"; printf '#!/bin/sh\necho "brew $*" >> "$STUBLOG"\n[ "$1" = audit ] && exit 1\nexit 0\n' > "$T/stubs/brew"
(cd "$W" && AGYX_TTY=$E/ans sh scripts/release.sh 0.1.3 >"$T/out" 2>&1 </dev/null); rc=$?
eq real-audit-fails "1,released" "$rc,$(git -C "$E/origin.git" tag -l v0.1.3 | sed 's/.*/released/')"
printf '#!/bin/sh\necho "brew $*" >> "$STUBLOG"\n' > "$T/stubs/brew"
# the tap path can come from AGYX_TAP_DIR
mk; mv "$E/homebrew-tap" "$E/mytap"; rel --dry-run 0.1.3; eq dry-run-default-tap-missing "1" "$?"
(cd "$W" && AGYX_TAP_DIR=$E/mytap sh scripts/release.sh --dry-run 0.1.3 >"$T/out" 2>&1 </dev/null); eq dry-run-tap-env "0" "$?"

# beta argument validation
mk
rel 0.1.3-beta; eq args-beta-no-num "2" "$?"
rel 0.1.3-beta.0; eq args-beta-zero "2" "$?"
rel 0.1.3-beta.01; eq args-beta-leading-zero "2" "$?"
rel 0.1.3-alpha.1; eq args-alpha "2" "$?"
rel --beta 0.1.3; eq args-beta-flag-stable "2" "$?"

# beta failed checks: detached HEAD and AGYX_VERSION mismatch
mk; printf 'AGYX_VERSION=0.2.0-beta.1 # x\n' > "$W/runtime/sync.sh"; git -C "$W" commit -q -am beta
git -C "$W" checkout -q --detach HEAD; refuses beta-check-detached 0.2.0-beta.1
mk; git -C "$W" switch -q -c feat/test; printf 'other=1\n' > "$W/runtime/sync.sh"; git -C "$W" commit -q -am v; refuses beta-check-agyx-version 0.2.0-beta.1

# beta dry-run on feature branch (Formula/agyx.rb stays at v0.1.3)
mk; git -C "$W" switch -q -c feat/test
printf 'AGYX_VERSION=0.2.0-beta.1 # x\n' > "$W/runtime/sync.sh"; git -C "$W" commit -q -am beta
rel --dry-run 0.2.0-beta.1; rc=$?
eq beta-dry-run-exit "0" "$rc"
eq beta-dry-run-untouched "untouched,$ORIGHEAD,none" "$(untouched),$(git -C "$E/origin.git" rev-parse main),$(git -C "$W" tag -l v0.2.0-beta.1 | grep . || echo none)"
eq beta-dry-run-commands "1,1,1,1,1,1,1,1" "$(grep -c '+ git archive --format=tar.gz --prefix=agyx-0.2.0-beta.1/ -o <tarball> v0.2.0-beta.1$' "$T/out"),$(grep -c '+ gh release create v0.2.0-beta.1 <tarball> --prerelease --notes-file <CHANGELOG.md section>$' "$T/out"),$(grep -c '+ curl -fsSL -o <tarball> https://github.com/iamdin/agyx/releases/download/v0.2.0-beta.1/agyx-0.2.0-beta.1.tar.gz$' "$T/out"),$(grep -c 'push origin feat/test v0.2.0-beta.1' "$T/out"),$(grep -c '+ write Formula/agyx-beta.rb into ' "$T/out"),$(grep -c 'commit -q -m agyx-beta 0.2.0-beta.1' "$T/out"),$(grep -c 'brew audit --strict --online iamdin/tap/agyx-beta' "$T/out"),$(grep -c 'on branch feat/test (beta release)' "$T/out")"

# beta real run (0.2.0-beta.1): rewrites existing conflicts_with "agyx-beta" and top comment, keeps tap Formula/agyx.rb untouched
mk
mkdir -p "$E/homebrew-tap/Formula"
printf 'stable-formula\n' > "$E/homebrew-tap/Formula/agyx.rb"
git -C "$E/homebrew-tap" add Formula/agyx.rb; git -C "$E/homebrew-tap" commit -q -m stable; git -C "$E/homebrew-tap" push -q origin main 2>/dev/null
git -C "$W" switch -q -c feat/test
printf 'AGYX_VERSION=0.2.0-beta.1 # x\n' > "$W/runtime/sync.sh"
printf '# This file is published in the tap repository iamdin/homebrew-tap (Formula/agyx.rb).\nclass Agyx < Formula\n  url "https://github.com/iamdin/agyx/releases/download/v0.1.3/agyx-0.1.3.tar.gz"\n  # PLACEHOLDER: fill in\n  sha256 "0000000000000000000000000000000000000000000000000000000000000000"\n  license "MIT"\n  conflicts_with "agyx-beta", because: "both install agyx"\nend\n' > "$W/Formula/agyx.rb"
git -C "$W" commit -q -am beta1
printf 'y\n' > "$E/ans"
(cd "$W" && AGYX_TTY=$E/ans sh scripts/release.sh 0.2.0-beta.1 >"$T/out" 2>&1 </dev/null); rc=$?
eq beta-real-exit "0" "$rc"
eq beta-real-tag-annotated "tag/tag" "$(git -C "$W" cat-file -t v0.2.0-beta.1)/$(git -C "$E/origin.git" cat-file -t v0.2.0-beta.1)"
eq beta-real-branch-pushed "$(git -C "$W" rev-parse feat/test),$ORIGHEAD" "$(git -C "$E/origin.git" rev-parse feat/test),$(git -C "$E/origin.git" rev-parse main)"
eq beta-real-gh "1" "$(grep -Ec '^gh release create v0\.2\.0-beta\.1 .*/agyx-0\.2\.0-beta\.1\.tar\.gz --prerelease --notes-file [^ ]*$' "$STUBLOG")"
eq beta-real-notes "- beta one" "$(cat "$STUBLOG.notes")"
eq beta-real-archive-contents "1" "$(grep -Fxc 'agyx-0.2.0-beta.1/runtime/sync.sh' "$STUBLOG.tar")"
eq beta-real-curl-url "curl -fsSL -o $(grep -o '[^ ]*src.tar.gz' "$STUBLOG") https://github.com/iamdin/agyx/releases/download/v0.2.0-beta.1/agyx-0.2.0-beta.1.tar.gz" "$(grep '^curl ' "$STUBLOG")"
eq beta-real-brew "brew update --quiet|brew audit --strict --online iamdin/tap/agyx-beta" "$(grep '^brew ' "$STUBLOG" | tr '\n' '|' | sed 's/|$//')"
eq beta-real-tap-commit "agyx-beta 0.2.0-beta.1" "$(git -C "$E/tap-origin.git" log -1 --format=%s main)"
beta_rb=$(git -C "$E/tap-origin.git" show main:Formula/agyx-beta.rb)
eq beta-real-tap-formula "1,1,1,1,1,0" "$(printf '%s\n' "$beta_rb" | grep -c '^# Beta formula in the tap repository iamdin/homebrew-tap (Formula/agyx-beta.rb)\.$'),$(printf '%s\n' "$beta_rb" | grep -c '^class AgyxBeta < Formula$'),$(printf '%s\n' "$beta_rb" | grep -c 'url "https://github.com/iamdin/agyx/releases/download/v0.2.0-beta.1/agyx-0.2.0-beta.1.tar.gz"'),$(printf '%s\n' "$beta_rb" | grep -c "sha256 \"$SHA\""),$(printf '%s\n' "$beta_rb" | grep -c '^  conflicts_with "agyx", because: "both install agyx"$'),$(printf '%s\n' "$beta_rb" | grep -c 'PLACEHOLDER\|0000000000\|agyx-beta",')"
eq beta-real-stable-untouched "stable-formula" "$(git -C "$E/tap-origin.git" show main:Formula/agyx.rb)"

# beta real run (--beta 0.2.0-beta.2): minimal formula without conflicts_with inserts it after sha256
mk; git -C "$W" switch -q -c feat/test
printf 'AGYX_VERSION=0.2.0-beta.2 # x\n' > "$W/runtime/sync.sh"
git -C "$W" commit -q -am beta2
printf 'y\n' > "$E/ans"
(cd "$W" && AGYX_TTY=$E/ans sh scripts/release.sh --beta 0.2.0-beta.2 >"$T/out" 2>&1 </dev/null); rc=$?
eq beta-flag-real-exit "0" "$rc"
eq beta-flag-real-gh "1" "$(grep -Ec '^gh release create v0\.2\.0-beta\.2 .*/agyx-0\.2\.0-beta\.2\.tar\.gz --prerelease --notes-file [^ ]*$' "$STUBLOG")"
eq beta-flag-real-notes "- beta two" "$(cat "$STUBLOG.notes")"
eq beta-flag-real-tap-commit "agyx-beta 0.2.0-beta.2" "$(git -C "$E/tap-origin.git" log -1 --format=%s main)"
beta2_rb=$(git -C "$E/tap-origin.git" show main:Formula/agyx-beta.rb)
eq beta-flag-insert-conflicts "1,1,1" "$(printf '%s\n' "$beta2_rb" | grep -c '^class AgyxBeta < Formula$'),$(printf '%s\n' "$beta2_rb" | grep -c "sha256 \"$SHA\""),$(printf '%s\n' "$beta2_rb" | grep -c '^  conflicts_with "agyx", because: "both install agyx"$')"

# version bump: '## Unreleased', AGYX_VERSION and the stable formula url, committed as VERSION
unrel() { # prepend '## Unreleased' to the changelog and commit
  { printf '# Changelog\n\n## Unreleased\n\n- new thing\n'; sed 1d "$W/CHANGELOG.md"; } > "$E/cl"; mv "$E/cl" "$W/CHANGELOG.md"
  git -C "$W" commit -q -am unreleased; git -C "$W" push -q origin HEAD 2>/dev/null
}
mk; unrel; head=$(git -C "$W" rev-parse HEAD); rel --dry-run 0.1.4; rc=$?
eq bump-dry-run "0,$head,,untouched" "$rc,$(git -C "$W" rev-parse HEAD),$(git -C "$W" status --porcelain),$(untouched)"
eq bump-dry-run-curl-url "1,0" "$(grep -c '+ curl -fsSL -o <tarball> https://github.com/iamdin/agyx/releases/download/v0.1.4/agyx-0.1.4.tar.gz$' "$T/out"),$(grep -c 'curl.*v0.1.3' "$T/out")"
eq bump-dry-run-prints "1,1,1,1,1" "$(grep -c "+ CHANGELOG.md: '## Unreleased' -> '## 0.1.4'" "$T/out"),$(grep -c '+ runtime/sync.sh: AGYX_VERSION=0.1.4' "$T/out"),$(grep -c '+ Formula/agyx.rb: url v0.1.4/agyx-0.1.4.tar.gz' "$T/out"),$(grep -c '+ git commit -q -m 0.1.4 -- CHANGELOG.md runtime/sync.sh Formula/agyx.rb' "$T/out"),$(grep -c 'ok   AGYX_VERSION is 0.1.4' "$T/out")"
mk; unrel; rel --yes 0.1.4; rc=$?
eq bump-real "0,0.1.4,tag" "$rc,$(git -C "$E/origin.git" log -1 --format=%s main),$(git -C "$E/origin.git" cat-file -t v0.1.4)"
eq bump-real-files "1,1,1,0" "$(git -C "$E/origin.git" show main:CHANGELOG.md | grep -cx '## 0.1.4'),$(git -C "$E/origin.git" show main:runtime/sync.sh | grep -cx 'AGYX_VERSION=0.1.4 # x'),$(git -C "$E/origin.git" show main:Formula/agyx.rb | grep -c 'releases/download/v0.1.4/agyx-0.1.4.tar.gz'),$(git -C "$E/origin.git" show main:CHANGELOG.md | grep -c Unreleased)"
eq bump-real-notes "- new thing" "$(cat "$STUBLOG.notes")"
eq yes-not-asked "0,1" "$(grep -c 'Release 0.1.4?' "$T/out"),$(grep -c -- '--yes: not asking' "$T/out")"
mk; git -C "$W" switch -q -c feat/test; unrel; rel --yes 0.2.0-beta.3; rc=$?
eq bump-beta "0,0.2.0-beta.3,1,1" "$rc,$(git -C "$E/origin.git" log -1 --format=%s feat/test),$(git -C "$E/origin.git" show feat/test:runtime/sync.sh | grep -cx 'AGYX_VERSION=0.2.0-beta.3 # x'),$(git -C "$E/origin.git" show feat/test:Formula/agyx.rb | grep -c 'v0.1.3/agyx-0.1.3')"
mk; unrel; printf 'n\n' > "$E/ans"
(cd "$W" && AGYX_TTY=$E/ans sh scripts/release.sh 0.1.4 >"$T/out" 2>&1 </dev/null); rc=$?
eq bump-then-cancel "1,untouched,0.1.4" "$rc,$(untouched),$(git -C "$W" log -1 --format=%s)"

# detached HEAD (a worktree or clone) counts as main when it is the local or origin main commit
mk; git -C "$W" checkout -q --detach; rel --yes 0.1.3; rc=$?
eq detached-local-main "0,tag,$(git -C "$W" rev-parse HEAD)" "$rc,$(git -C "$E/origin.git" cat-file -t v0.1.3),$(git -C "$E/origin.git" rev-parse main)"
eq detached-push-ref "1" "$(grep -c 'push origin HEAD:main v0.1.3' "$T/out")"
mk; unrel; git -C "$W" checkout -q --detach; git -C "$W" branch -q -f main HEAD~1; rel --yes 0.1.4; rc=$?
eq detached-origin-main-bumped "0,0.1.4,$(git -C "$W" rev-parse HEAD)" "$rc,$(git -C "$E/origin.git" log -1 --format=%s main),$(git -C "$E/origin.git" rev-parse main)"
mk; git -C "$W" checkout -q --detach HEAD~1; refuses detached-not-main 0.1.3
eq detached-not-main-msg "1" "$(grep -c 'not on main (on a detached HEAD)' "$T/out")"

echo "passed: $pass, failed: $fail"
[ "$fail" = 0 ]
