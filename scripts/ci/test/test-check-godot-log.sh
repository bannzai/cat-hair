#!/usr/bin/env bash
# scripts/ci/check-godot-log.sh のテスト。止まるべきログと、それに似ているが通るべきログの両側で exit code を
# 確かめる。一時ディレクトリは終了時に消すため、何度実行しても結果は同じ (冪等)。
# 使い方: bash scripts/ci/test/test-check-godot-log.sh (リポジトリのどこからでも実行できる)
# exit code: 0 = 全件 PASS / 1 = FAIL あり
set -u
target="$(cd "$(dirname "$0")/.." && pwd)/check-godot-log.sh"
failed=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# 名前・期待する exit code・ログの中身・検査に渡すオプション (省略可) を受け取り、検査の exit code が期待と違えば
# FAIL として記録する
expect() {
  printf '%s\n' "$3" > "$work/godot.log"
  bash "$target" ${4:+"$4"} "$work/godot.log" > /dev/null 2>&1
  actual=$?
  if [ "$actual" -eq "$2" ]; then
    echo "PASS: $1"
  else
    echo "FAIL: $1 (期待 exit=$2 実際 exit=$actual)"
    failed=1
  fi
}

vsync_line='WARNING: Could not set V-Sync mode, as changing V-Sync mode is not supported by the graphics driver.'
imk_line='ERROR: error messaging the mach port for IMKCFRunLoopWakeUpReliable'

expect "ERROR: の行は止まる" 1 $'cat-hair boot\nERROR: Condition "p_null" is true.\n   at: load (core/io/resource_loader.cpp:1)'
expect "WARNING: の行は止まる" 1 $'cat-hair boot\nWARNING: ObjectDB instances leaked at exit'
expect "SCRIPT ERROR: の行は止まる" 1 $'SCRIPT ERROR: Invalid call. Nonexistent function \'foo\' in base \'Node\'.'
expect "SHADER ERROR: の行は止まる" 1 $'SHADER ERROR: Unknown identifier in expression: \'albedo_color\'.'
expect "SCRIPT WARNING: の行は止まる" 1 'SCRIPT WARNING: 未使用の変数'
expect "SHADER WARNING: の行は止まる" 1 'SHADER WARNING: 未使用の uniform'
expect "最後の行だけが ERROR: でも止まる" 1 $'cat-hair boot\nselfcheck OK\nERROR: 終了時のエラー'
expect "正常な行だけのログは通る" 0 $'cat-hair boot\nselfcheck OK\nexit=0'
expect "空のログは通る" 0 ""
expect "print の文の途中の ERROR: / WARNING: は通る" 0 $'毛の読み込み ERROR: なし\nprint した文の WARNING: も行頭でない'
expect "小文字の error / warning の語は通る" 0 $'error: 小文字\nwarning: 小文字\nno errors, no warnings'
expect "続きの「   at:」の行だけなら通る" 0 '   at: load (ERROR: core/io/resource_loader.cpp:1)'
expect "字下げした ERROR: は通る" 0 '  ERROR: 行頭でない'
expect "コロンの無い ERROR / WARNING は通る" 0 $'ERROR なし\nWARNING なし\nERRORS: 0\nWARNINGS: 0'
expect "SCRIPT / SHADER 以外の語が前に付く ERROR: は通る" 0 $'USER ERROR: 対象外\nSCRIPTERROR: 空白が無い'

expect "--windowed では V-Sync の行だけなら通る" 0 "$vsync_line" --windowed
expect "--windowed では IMK の行だけなら通る" 0 "$imk_line" --windowed
expect "--windowed では V-Sync と IMK の行だけなら通る" 0 "$vsync_line"$'\n'"$imk_line" --windowed
expect "--windowed でも正常な行だけのログは通る" 0 $'cat-hair boot\nscreenshot OK' --windowed
expect "--windowed でも除外の対象に似た別の WARNING は止まる" 1 'WARNING: Could not set window mode' --windowed
expect "--windowed でも別の ERROR は止まる" 1 'ERROR: Could not create RenderingDevice' --windowed
expect "--windowed でも V-Sync の行と別の ERROR が混ざると止まる" 1 "$vsync_line"$'\nERROR: Condition "p_null" is true.' --windowed
expect "--windowed でも IMK の行と別の SCRIPT ERROR が混ざると止まる" 1 $'SCRIPT ERROR: Invalid call.\n'"$imk_line" --windowed
expect "--windowed を付けないと V-Sync の行は止まる" 1 "$vsync_line"
expect "--windowed を付けないと IMK の行は止まる" 1 "$imk_line"

# NUL を含むログ (GNU grep がバイナリと判定する) でも ERROR: の行で止まることを確かめる。bash の変数は NUL を
# 持てないため、expect を使わず printf でログを直に書く
for option in "" --windowed; do
  printf 'cat-hair boot\nERROR: Condition "p_null" is true.\n\000\n' > "$work/nul.log"
  bash "$target" ${option:+"$option"} "$work/nul.log" > /dev/null 2>&1
  actual=$?
  if [ "$actual" -eq 1 ]; then
    echo "PASS: NUL を含むログでも ERROR: の行は止まる (${option:-オプションなし})"
  else
    echo "FAIL: NUL を含むログでも ERROR: の行は止まる (${option:-オプションなし}) (期待 exit=1 実際 exit=$actual)"
    failed=1
  fi
done

# grep がログを読めずに失敗した時 (ディレクトリを渡した時。-r の判定は通る) も、検査を通さないことを確かめる
mkdir -p "$work/log-dir"
bash "$target" "$work/log-dir" > /dev/null 2>&1
actual=$?
if [ "$actual" -eq 1 ]; then
  echo "PASS: ディレクトリを渡すと失敗する"
else
  echo "FAIL: ディレクトリを渡すと失敗する (期待 exit=1 実際 exit=$actual)"
  failed=1
fi

bash "$target" "$work/missing.log" > /dev/null 2>&1
actual=$?
if [ "$actual" -eq 1 ]; then
  echo "PASS: 無いログは失敗する"
else
  echo "FAIL: 無いログは失敗する (期待 exit=1 実際 exit=$actual)"
  failed=1
fi

exit "$failed"
