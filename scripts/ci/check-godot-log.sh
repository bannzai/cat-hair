#!/usr/bin/env bash
# Godot のログに、エラー・警告の行が無いかを検査する。Makefile の各 target が、Godot の exit code と完了の行に
# 加えて実行する (Godot は WARNING / ERROR を出しても exit 0 で終わることがある)。
# 何も書き換えないため、同じログで何度実行しても結果は同じ (冪等)。
#
# 使い方: check-godot-log.sh [--windowed] <ログのパス>
#   --windowed: 描画付きで起動した target のログ。描画に影響しない OS / ドライバ由来の行を検査から除く
# exit code: 0 = エラー・警告の行が無い / 1 = ある (該当の行を出す)、またはログを読めない
set -u

windowed=0
if [ "${1:-}" = "--windowed" ]; then
  windowed=1
  shift
fi
log="${1:-}"
if [ ! -r "$log" ]; then
  echo "ログを読めません: $log" >&2
  exit 1
fi

# Godot がログに出すエラー・警告の行頭 (core/io/logger.h の error_type_string: ERROR / WARNING / SCRIPT ERROR /
# SHADER ERROR。push_error は ERROR、GDScript の実行時エラーは SCRIPT ERROR)。stdout が端末でない時は色コードが
# 付かない (drivers/unix/os_unix.cpp の UnixTerminalLogger)。行頭で絞るため、print の文に error /
# warning の語があっても落ちない。続く「   at: ...」の行は対象外 (本体の行で検出できる)
# -a: NUL や不正な UTF-8 を含むログを GNU grep がバイナリと判定すると、一致した行を出さないため、テキストとして読む
found=$(grep -a -E '^(SCRIPT |SHADER )?(ERROR|WARNING):' "$log")
# grep は一致が無いと 1、ログを読めないと 2 以上で終わる。読めなかった時に一致なしとして通さない
if [ $? -ge 2 ]; then
  echo "ログを検査できません: $log" >&2
  exit 1
fi

# 描画付き起動でだけ出る、描画に影響しない OS / ドライバ由来の行
# (llvmpipe は V-Sync を設定できない WARNING を毎回 1 件出す。macOS は入力メソッドの mach port のエラーを稀に出す)
if [ "$windowed" -eq 1 ]; then
  found=$(printf '%s\n' "$found" | grep -a -v -e 'Could not set V-Sync mode' -e 'IMKCFRunLoopWakeUpReliable')
fi

if [ -n "$found" ]; then
  printf '%s\n' "$found"
  exit 1
fi
