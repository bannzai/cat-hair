# Oh My Fur! (リポジトリ名は cat-hair)

屋敷の猫の毛を手で 1 本ずつ取るところから、道具と自動化で片付け続けるまでを遊ぶ、一人称 3D のインクリメンタルゲーム (Godot 4.7 / Steam)。仕様・スコープは [documents/PROJECT.md](documents/PROJECT.md)、判断の根拠 (仮説・判定基準・決めたこと・用語) は [documents/DIRECTION.md](documents/DIRECTION.md) を参照 (どちらも SSOT)。

## 制約

- C# (.NET 版 Godot) を導入しない。サーバー・計測 SDK を追加しない。Steamworks SDK (GodotSteam 等) は別 ADR で決めてから追加する (根拠: [ADR 0001](documents/adr/0001-godot-gdscript-steam-desktop-no-backend.md))
- レンダラは Forward+ (`forward_plus` / Vulkan。根拠: [ADR 0002](documents/adr/0002-forward-plus-renderer-and-multimesh-hair.md))。変える時は別 ADR を書き、CI の描画付きの job が新しいレンダラで動くことを同じ PR で確かめる (根拠: ADR 0001・0002)

## 検証方法

ビルド・テスト・Godot の起動・ブラウザをどのマシンで動かすかは、このリポジトリでは決めず、ユーザー設定 (`~/.claude/CLAUDE.md` と、`~/.claude/documents/rules/game-repositories-skip-ci-and-noncritical-reviews.md`、verify skill `~/.claude/skills/verify/SKILL.md` の「実行場所の判定」) に従う (根拠: [ADR 0003](documents/adr/0003-follow-user-settings-for-where-to-build-and-verify.md))。下は、このリポジトリに固有の入口だけを書く。

- Godot もブラウザも起動しない検査: `make lint` (gdlint)・`make check-generated`・`make uid`・`make clean`・`scripts/ci/test/` のシェルのテスト
- owner が手元で遊んで確かめる入口: `make run` (= 引数なしの `make`。検査・テストは含まない)
- CI (GitHub Actions の Linux ランナー。`.github/workflows/ci.yml`。ubuntu-24.04) を使う時: PR ごとに自動で動く CI は無い (ゲームの部分は PR の待ち時間を減らすため。owner の決定、issue #129)。PR の head を push したら `gh workflow run ci.yml --ref <ブランチ名>` で CI を手で起動し、`gh workflow run` が出力する run の URL の末尾から、その起動で作られた run の ID を得て (同じ commit で前に起動した run と取り違えないため。URL が出ない版の gh では、`gh run list --workflow ci.yml --event workflow_dispatch --commit <PR の head の SHA> --json databaseId,createdAt` で起動した時刻より後に作られた run を選ぶ) `gh run watch <run ID> --exit-status` で完了を待ち、その結果で成否を判断して、run の URL と結果を PR 本文に書く。失敗したら `gh run view <run ID> --log-failed` と artifact `cat-hair-check-logs` の `tmp/` の下の `*.log` を読む (`.uid` の検証のログは `tmp/uid-probe/` と `tmp/uidcheck-test/<ケース>/` の下)
- 見た目の確認は `make screenshot`・`make movie` の出力 (CI で動かした時は、同時に動く組ごとの artifact `cat-hair-screenshot-and-movie-<組>`。 `gh run download <run ID> -p 'cat-hair-screenshot-and-movie-*' -D tmp/artifact` で全部の組を取得すると、`tmp/artifact/<artifact の名前>/` の下に入る。組は `.github/workflows/ci.yml` の `matrix.group`) の PNG と、mp4 の末尾のフレーム (`ffmpeg -sseof -1 -i <mp4 のパス> -frames:v 1 tmp/movie-last.png`) を目視してから完了報告する
- webtunnel skill (GitHub Actions の Linux ランナー上の Chromium) で入力で変わる振る舞い (クリック・キーの長押しで画面や視点が変わること) を触って確かめる時: `.github/workflows/browser-session.yml` (Web エクスポートをランナー上の Chromium で開く) を起動する。`WEBTUNNEL_REPO=bannzai/cat-hair webtunnel-cli.sh up <セッション名> --software-webgl --wait` で起動し、`godot-web.sh --cdp <up が出した URL>` の `click`・`key --hold`・`shot` で操作と撮影を行い、撮った PNG を目視して、終わったら `WEBTUNNEL_REPO=bannzai/cat-hair webtunnel-cli.sh down <セッション名>` で止める。`WEBTUNNEL_REPO` は `up` と `down` の両方に付ける (省くと CLI は bannzai/webtunnel の run を探し、`down` は何も止めないまま exit 0 で終わる)。`webtunnel-cli.sh` と `godot-web.sh` は PATH に無いため、`bash ~/.agents/skills/webtunnel/scripts/<スクリプト名>` で実行する (2026-11-26 に main で、「はじめる」のクリックで屋敷の画面に切り替わることと、W の 1 秒の長押しで前進することを確かめた)。PR のブランチで確かめる時は `up` に `--ref <ブランチ名>` を付ける (同じ日に、指定したブランチの commit で run が起動することを確かめた)。Web 版の絵は影が無く、デスクトップ版 (Forward+) の絵と違う (https://github.com/bannzai/cat-hair/pull/29 の実測で撮った画面と、CI の撮影の比較) ため、見た目の確認には使わず上の `make screenshot`・`make movie` の出力を使う
- 紹介ページと法務ドキュメント (`docs/`) か `.github/workflows/docs-screenshot.yml` を変えた時に GitHub Pages と同じ組み立てで確かめる入口: `gh workflow run docs-screenshot.yml --ref <ブランチ名>` で `.github/workflows/docs-screenshot.yml` を手で起動し、GitHub Pages と同じ Jekyll で組み立てて検査する。CI と同じ手順で起動した run の ID を得て `gh run watch <run ID> --exit-status` で成功を待ち、撮った artifact `cat-hair-docs-screenshot` (紹介ページの幅 1280 と 390、利用規約の先頭の PNG) を `gh run download <run ID> -n cat-hair-docs-screenshot` で取得して目視する
- CI の描画は GPU の無いランナーのソフトウェア描画 (Mesa lavapipe / llvmpipe) で、fps は実機の性能を示さない。標準のランナーは 4 コア・メモリ 16 GB (https://docs.github.com/en/actions/reference/runners/github-hosted-runners の public リポジトリ向けの表) で、1 フレームの描画は 10 万本で 311 ms、100 万本で 1,715 ms かかった (main の CI run 46600635790 の artifact `cat-hair-screenshot-and-movie` の `hairbench.json`)
- 機能の開発の動作確認は、毛の本数を減らして行う (検証スクリプトの中では調整値の `hair_count`、起動する時は引数 `--hair-count=<本数>`。`scripts/data/mansion_tuning.gd`)
- 毛の本数で結果が変わる確認 (既定の本数やそれより多い本数での挙動、fps などの性能) は、余った Mac (`remote-mac run bannzai/cat-hair <push 済みのブランチ> -- '<コマンド>'`)、このマシンの順に実行する。余った Mac で実行できない時 (`remote-mac check bannzai/cat-hair` の失敗、向こうに Godot 4.7 が無い等) はこのマシンで実行し、理由を完了報告に書く (上の項目のとおり、GPU の無い CI のランナーの fps は実機の性能を示さず、既定の本数では 1 フレームの描画に 1 秒を超えるため、GPU のある Mac で行う。owner の指示 2026-12-03。この確認に余った Mac を使うことは owner が指示済みのため、`~/.claude/documents/rules/two-macs-by-tailscale-hostname.md` の「使ってよいかを owner に聞く」を挟まない)

各 target の内容と成功条件 (手で起動した CI が実行する。`GODOT` 未指定時の既定は macOS の `/Applications/Godot.app/Contents/MacOS/Godot`、CI では Linux バイナリを渡す):

| 目的 | コマンド | 成功条件 |
|---|---|---|
| lint | `make lint` (`gdlint scripts/`) | exit 0 |
| Godot の付随ファイルの commit 漏れの検査 (Godot を起動しない。push の前に実行する) | `make check-generated` | exit 0 かつ `check-generated OK` が出る (.gd の `.uid` が index に無い・作業ツリーの `.uid` / `.import` が未 commit なら、そのパスを出して失敗する) |
| 足した `.gd` の `.uid` を作る (Godot を起動しない) | `make uid` | exit 0 で、作った `.uid` のパスが出る (作業ツリーに既にある `.uid` は書き換えない) |
| CI と Makefile が使うシェルスクリプト (`scripts/ci/`) のテスト | `bash scripts/ci/test/<名前>.sh` (`scripts/ci/test/` の各ファイル) | exit 0 (全件 PASS) |
| アセットインポート (初回・素材追加後) | `make import` | exit 0 かつ `tmp/import.log` に WARNING / ERROR 行がない |
| 起動検証 (メインシーン・スクリプトのロード) | `make check` | exit 0 かつ `tmp/check.log` に `cat-hair boot` が出力され、WARNING / ERROR 行がない |
| ロジック検証 (ゲームのルールの計算・プロジェクト設定・メインシーンのロード。一覧は `scripts/dev/selfcheck.gd`) | `make selfcheck` | exit 0 かつ `tmp/selfcheck.log` に `selfcheck OK` が出力され、WARNING / ERROR 行がない |
| 入力統合テスト (メインシーンを動かし、画面の遷移と入力で変わる振る舞いを確かめる。一覧は `scripts/dev/integration.gd`) | `make integration` | exit 0 かつ `tmp/integration.log` に `integration OK` が出力され、WARNING / ERROR 行がない |
| 検証の土台の失敗の経路 (わざと失敗する検証を動かし、失敗として終わることを確かめる。`scripts/dev/failure_path_check.gd`) | `make failure-path` | exit 0 (Godot は exit 1 で終わり、`tmp/failure-path.log` に FAIL の行があり、完了の行が無い) |
| 全部の `.gd.uid` を Godot が識別子として読め、Godot の書く表記と一致し、スクリプトに結び付いていることの検証 (`scripts/dev/uid_check.gd`。CI の check-and-export が `make uid` の `.uid` を足して実行し、壊れた `.uid` で落ちることを `scripts/ci/test/test-uidcheck.sh` で確かめる) | `make uidcheck` | exit 0 かつ `tmp/uidcheck.log` に `uid_check OK` が出力され、WARNING / ERROR 行がない |
| headless 検証の一括実行 (lint → check → selfcheck → integration → failure-path) | `make test` | exit 0 |
| 人の操作なしで終わる検査・テスト・ビルドの一括実行 (test → build-all) | `make verify` | exit 0 |
| スクリーンショット (代表画面。headless の検証では見た目の崩れを検出できない) | `make screenshot` | exit 0 かつ `tmp/screenshot.log` に `screenshot OK` が出力され、WARNING / ERROR 行がなく、`tmp/screenshot-*.png` が生成される |
| 起動の録画 (操作なしの起動〜メインシーンの表示。起動直後の描画崩れ・真っ黒を検出する) | `make movie` | exit 0 かつ `tmp/movie.mp4` が生成され、末尾のフレームの輝度平均が基準以上 (ffmpeg が必要) |
| 自動テストプレイ (bot が屋敷をはじめから遊び、最初の道具を買う・最初の掃除ロボットを置く・住人全員がご機嫌になる・次の建物へ進むまでのゲーム内の分を測る。bot は `scripts/dev/playtest_bot.gd`、1 手の選び方と人の操作の秒の見積もりは `scripts/dev/playtest_bot_policy.gd`。CI の check-and-export が実行し、結果を artifact `cat-hair-simulate` に上げる。値段・本数・秒数を変えたら結果を見て、DIRECTION.md「判定基準」の所要時間に収まるかを確かめる) | `make simulate` | exit 0 かつ `tmp/simulate.log` に `simulate OK` が出力され、WARNING / ERROR 行がなく、`tmp/simulate.json` が生成される |
| 自動テストプレイの録画 (同じ bot が 1 フレームに数手ずつ早送りで遊び、道具を買い掃除ロボットを置く様子を撮る。CI の screenshot-and-movie が実行し、artifact `cat-hair-screenshot-and-movie-playtest-and-scenebench` に入る) | `make playtest` | exit 0 かつ `tmp/playtest.log` に `playtest OK` が出力され、WARNING / ERROR 行がなく、`tmp/playtest.mp4` の末尾のフレームの輝度平均が基準以上 |
| 毛の描画ベンチマーク (1,000〜1,000,000 本の描画可否・1 フレームの描画時間・1 本削除・本数ごとの PNG) | `make hairbench` | exit 0 かつ `tmp/hairbench.log` に `hairbench OK` が出力され、WARNING / ERROR 行がなく、`tmp/hairbench.json` と `tmp/hairbench-*.png` が生成される |
| ゲームをエディタなしで起動 (人が遊んで確かめる。アセットのインポートを含む)。引数なしの `make` の実行対象 | `make run` (= `make`) | ウィンドウが開きメインシーンが表示される |
| デスクトップエクスポート | `make build-macos` / `make build-windows` / `make build-linux` / `make build-all` | exit 0 で `build/<platform>/` に成果物が生成され、`tmp/build-<platform>.godot.log` に WARNING / ERROR 行がない |
| Web エクスポート (配布しない。`.github/workflows/browser-session.yml` がランナー上のブラウザで開くためだけに使い、`build-all` に含めない) | `make build-web` | exit 0 で `build/web/` に `index.html`・`index.wasm`・`index.pck` が生成され、`tmp/build-web.godot.log` に WARNING / ERROR 行がない |

- 画面や状態を追加したら `scripts/dev/screenshot.gd` の `_capture_scenes()` に撮影を足し、入力で変わる振る舞いは `scripts/dev/integration.gd` に、純粋な計算は `scripts/dev/selfcheck.gd` に検証を足す
- Godot の起動にはすべて `--log-file` を付ける (Makefile の `ENGINE_LOG`)。付けないと Godot が `user://` にログを書こうとし、書き込みを拒否するサンドボックスでは起動に失敗する
- `--script` で動かす検証 (selfcheck / integration / screenshot と、以後足す target) には `--quit-after` の上限 (Makefile の `SCRIPT_FLAGS`) を付ける。検証スクリプトが実行時エラーで `quit()` に届かないと Godot が終わらず、CI の job が `timeout-minutes` まで待つため。上限で終わった時は exit code が 0 になるので、各 target は完了の行 (`selfcheck OK` 等) で失敗を検出する
- ログは `tmp/*.log` に保存して全文を WARNING / ERROR 検査する (`tail` で切り詰めて判定しない)。検査は Godot のメッセージの行頭 (`ERROR:` / `WARNING:` / `SCRIPT ERROR:` / `SHADER ERROR:`。判定は `scripts/ci/check-godot-log.sh`) に絞ってあり、`print` の文に error / warning の語が入っても落ちない
- スクリプト・素材を追加したら、Godot が生成する `.uid` / `.import` を commit する (`~/.claude/rules/coding-rules-godot-gdscript-and-project-layout.md`)。Godot を起動しない手元では、`.gd` を足したら `make uid` で `.uid` を作って同じ commit に入れ、`.gd` を改名・移動する時は `make uid` で作り直さずに `.gd.uid` も一緒に `git mv` し (識別子が変わると `uid://` での参照が切れるため)、push の前に `make check-generated` が通ることを確かめる。`.import` (素材の取り込みの設定) は Godot が作る (`make import`) ため、Godot を起動しない手元では作れない。CI で動かした時は、CI の check-and-export が未 commit の `.import` を見つけて失敗し artifact `cat-hair-generated` に上げる。`gh run download <run ID> -n cat-hair-generated -D .` で取り出して (`assets/<名前>.<拡張子>.import` 等の位置にそのまま入る) commit し、push し直す
- エクスポートには Godot 4.7 の export templates が要る。CI は `.github/actions/setup-godot` が tpz から必要なテンプレートだけを取り出してキャッシュする (キャッシュキーはテンプレートの一覧のハッシュ)

## 規約

- コーディング規約は `~/.claude/rules/` の Godot・素材ライセンスの規約に従う。プロジェクト固有の規約を足す時は `.claude/rules/` に置く (今は無い)
- 見た目 (形・色・材質・光) を作る・変える時は、先に [documents/ART_STYLE.md](documents/ART_STYLE.md) (絵柄の決まりと、決まりを作る共通のコードの場所) を読む
- 屋敷・建物と、そこに置く物を作る・変える時は、先に [documents/STAGE_MAKING_NOTES.md](documents/STAGE_MAKING_NOTES.md) (owner が指摘した不自然さと作り方の気づき) を読む
- 文書・画面の文言・コードのコメントでは、プロダクト固有の言葉を `documents/DIRECTION.md`「用語」の名前で書く (例: 道具は「粘着ローラー」と書き、他社の登録商標とされる呼び名を使わない)
