# 0003. ビルドと動作確認をどのマシンで行うかは、このリポジトリで決めず、ユーザー設定に従う

## Status

Accepted (2026-12-19)。[0001](0001-godot-gdscript-steam-desktop-no-backend.md) のうち、ビルドと動作確認を行うマシンの決定を置き換える

## Context

- 0001 (2026-11-25) は、開発マシン (macOS) の負荷を避けるため、ビルド・Godot の起動・描画付きの撮影・ブラウザやシミュレーターでの動作確認を開発マシンで実行せず、GitHub Actions のランナー・webtunnel・simtunnel・(private に変えたら) Devin で行うと決めた
- owner は、どのマシンでビルド・テスト・動作確認を行うかを全リポジトリ共通の設定 (`~/.claude/` の CLAUDE.md・rule・skill。以下「ユーザー設定」) で決めている。ゲームのリポジトリの実行場所は `~/.claude/documents/rules/game-repositories-skip-ci-and-noncritical-reviews.md` と verify skill の「実行場所の判定」が決める
- 同じ決まりをユーザー設定とリポジトリの 2 か所に書くと片方だけが古くなる。別のリポジトリ (bannzai/kingram) では、ユーザー設定が 2026-12-16 に変わった後も AGENTS.md の古い決まりに agent が従い、GitHub の macOS ランナーを待って作業が何時間も遅れた
- owner の指示 (2026-12-19): 「各リポジトリで、ユーザー設定と違うmacOSのポリシーが書いてある場合は削除。特別な理由がある場合はそのまま」「このリポジトリでもユーザー設定を優先すること」 (起票元: https://github.com/bannzai/castle/issues/4575 )

## Decision

- ビルド・テスト・Godot の起動・ブラウザをどのマシンで動かすかを、このリポジトリの文書で決めない。ユーザー設定に従う
- AGENTS.md の「検証方法」には、このリポジトリに固有の入口 (Makefile の target、CI と webtunnel の workflow、artifact の取り出し方、Godot を起動しない検査) だけを書く
- 毛の本数で結果が変わる確認 (既定の本数以上での挙動・fps) は、今までどおり余った Mac、手元の Mac の順に行う。GPU の無い CI のランナーのソフトウェア描画では fps が実機の性能を示さず、既定の本数では 1 フレームの描画に 1 秒を超えるため (AGENTS.md「検証方法」の計測。owner の指示 2026-12-03)

## Consequences

- ユーザー設定が変わった時に、このリポジトリの文書を直さなくても新しい決まりが効く
- 0001 の Decision・Consequences の「開発マシンで Godot を起動しない」の部分は、本 ADR が置き換えた後は効かない (0001 の本文は書き換えない)
