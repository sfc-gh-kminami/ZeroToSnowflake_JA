# AGENTS.md — Zero to Snowflake JA ハンズオン

## プロジェクト概要
このリポジトリは Snowflake の "Zero to Snowflake" 日本語ハンズオンの教材です。
`tb_101` データベースには `setup.sql` および `scripts/vignette-*.sql` / `scripts/vignette-*.md` が構築したデモデータ・ダイナミックテーブル・ロール・ウェアハウス・ガバナンスポリシーが含まれており、これらはハンズオン全体を通じて一貫性が必要です。

## 言語に関する注意事項

このプロジェクトは**日本語話者向けのハンズオン**です。以下の点を厳守してください：

- **会話・応答はすべて日本語**で行うこと
- **コード内のコメントは日本語**で記述すること
- **処理ログ・ステータスメッセージは日本語**で出力すること（例: `'【Step 1】環境設定が完了しました'`）
- **エラーメッセージの説明やトラブルシューティングも日本語**で行うこと
- **マークダウンセルの説明文は日本語**で記述すること
- SQL文やPythonコードのキーワード・関数名はそのままで構いませんが、**説明やコメントは日本語**にすること
- **ユーザーへの追加の質問案（提案・選択肢）も日本語**で提示すること

## ガードレール
CoCo (Cortex Code) を使ってこのハンズオンを試す参加者の作業を壊さないよう、以下のルールを必ず守ってください。

### 保護対象（変更・削除禁止）

以下のオブジェクトは、ユーザーから明示的かつ具体的な指示（対象のフル修飾名を
含む）がない限り、`CREATE OR REPLACE` / `ALTER` / `DROP` / `TRUNCATE` /
`DELETE` / `UPDATE` などの破壊的操作を **絶対に行わないこと**。

- データベース `tb_101` 自体（`DROP DATABASE` / `CREATE OR REPLACE DATABASE` 禁止）
- 既存スキーマ: `tb_101.raw_pos`, `tb_101.raw_customer`, `tb_101.raw_support`,
  `tb_101.harmonized`, `tb_101.analytics`, `tb_101.governance`,
  `tb_101.semantic_layer` およびその配下の全テーブル・ビュー・ダイナミックテーブル・
  Semantic View・Cortex Search Service・Cortex Agent・カスタム AI 関数
  （第4章で作成する `tokyo_reviews_enriched`, `tokyo_voice_x_sales`, `tokyo_voice_x_sales_v`,
  `tokyo_review_search`, `tokyo_voice_sales_sv`, `tokyo_voice_bi_agent`, `analyze_truck_review` を含む）
- ロール: `tb_admin`, `tb_data_engineer`, `tb_dev`, `tb_analyst` とその権限設定
- ウェアハウス: `tb_de_wh`, `tb_dev_wh`, `tb_analyst_wh`, `tb_cortex_wh`
- コンピュートプール `tb_compute_pool`
- `governance` スキーマ内のタグ（`pii` 等）・マスキングポリシー・行アクセスポリシー
- `snowflake_intelligence` データベースおよびそこに登録された Agent
- `scripts/` 配下のファイル・`setup.sql`・`streamlit_apps/` 配下のコード
  （ユーザーから明示的な編集依頼があった場合のみ変更可）

### 自由に操作してよい領域

- スキーマ `tb_101.coco_handson`
  - 存在しない場合は作成してよい（`tb_data_engineer` ロールには
    `CREATE SCHEMA ON DATABASE tb_101` 権限が付与済み）
  - このスキーマ内のテーブル・ビュー・ダイナミックテーブルは自由に
    `CREATE` / `ALTER` / `DROP` してよい
  - 「練習用に〜を作って」「新しいパイプラインを試したい」といった依頼は、
    特に指示がない限りこのスキーマ内に作成すること
- Workspaces 上の HTML レポート（`.html`）および Dashboard 2.0（`.dash`）
  - 第4章ハンズオンなどでユーザーから HTML レポートや Dashboard 2.0 の作成・編集を
    依頼された場合、`tb_101` 配下の既存テーブル・ビュー・Semantic View を `SELECT` で
    参照してレポート（`.html`）やダッシュボード（`.dash`）を新規作成・更新してよい
    （保護対象オブジェクト自体への破壊的変更は行わないこと）

### 破壊的操作を求められた場合

保護対象への `CREATE OR REPLACE` / `DROP` / `TRUNCATE` / `DELETE` / `UPDATE` が
必要な場合は、実行前に対象のフル修飾オブジェクト名を明示してユーザーに確認を
取ること。確認が取れない場合は実行しない。

## その他

- コンテキスト設定は既存のハンズオンパターンに合わせ、
  `USE ROLE tb_data_engineer; USE WAREHOUSE tb_de_wh;` を基本とする。
- README.md / README_EN.md の内容と矛盾する提案をしないこと。
