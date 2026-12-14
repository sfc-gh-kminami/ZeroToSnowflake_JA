/***************************************************************************************************
Asset:        Zero to Snowflake - 効果測定ダッシュボード × 壁打ちエージェントを CoWork に届ける (4-2)
Version:      v8
Copyright(c): 2026 Snowflake Inc. All rights reserved.

ストーリー（4-1 からの続き）:
  4-1 では、非構造化レビューと構造化データの JOIN により、いま最も手を入れるべき対象
  （#181 Edward Clark の非EVトラック × 夕方〜夜シフト）を突き止め、役員向け HTML レポートで
  改善施策の着手が決まった。

  4-2 のゴールは、施策を打ちっぱなしにせず、店長・現場責任者が
  「効果測定ダッシュボード（Artifact 共有）を見ながら、そのまま AI と壁打ちできる環境」を
  CoWork 上に整えること。

  【前半：壁打ちエージェントを作る（SQL ワークシート完結）】
    頼れる壁打ち相手にするために必要な部品を 1 から順に作り、エージェントに束ねる:
      1. レビューを検索する RAG               → Cortex Search（憶測せず一次証言を引く力）
      2. 決められた指標で正確に答える仕組み    → Semantic View（ハルシネーションを防ぎ、
                                                 4-1 の集計式＝Metrics と普段の言い換え＝Synonyms を登録）
      3. 壁打ちパートナー本体の組み立て        → Cortex Agent（1 と 2 を束ねて CoWork へ登録）

  【後半：効果測定ダッシュボード作成・Artifact 共有 ＋ CoWork で使ってみる】
      4. 効果測定ダッシュボード作成 ＆ Artifact 共有 → Dashboard 2.0（集計タイルは Step 2 の指標を再利用）
      5. CoWork で店長体験                           → 共有ダッシュボードの確認 ＆ 壁打ちエージェントと3ターン対話

  【締め：継続運用デモ】
      6. 施策後に届く新着レビューを1行で自動反映     → CREATE AI FUNCTION（enrich_truck_review）

目次:
  0. セッションの初期設定
  1. [前半①] Cortex Search      — レビューを検索する RAG 部品を作る（日本語・PIIマスク済み＋属性フィルタ）
  2. [前半②] Semantic View      — 決められた指標（Metrics）とシノニム（Synonyms）を登録する
  3. [前半③] Cortex Agent       — RAG × 公式指標を束ねて「壁打ちパートナー」を CoWork へ登録する
  4. [後半①] Dashboard 2.0      — 効果測定ダッシュボードを作成し、Artifact として店長へ共有する
  5. [後半②] CoWork 店長体験    — 共有ダッシュボードを見ながら、作った壁打ちエージェントを使ってみる
  6. [締め]  継続運用デモ        — 施策後の新着レビューもカスタム AI 関数1行で同じ基盤へ流し込む

前提条件:
  - setup.sql および scripts/vignette-4_1.sql 実行済み
  - TB_101.ANALYTICS.TOKYO_VOICE_X_SALES が存在すること
***************************************************************************************************/

/*==================================================================================================
  【GUI ハンズオン用 コピペ文章・設定値まとめ（推奨フロー）】
  ※ 本ファイル後半の SQL（Step 1〜3）は、コード管理（CI/CD）や遅れた方向けのレスキュー用として残しています。
  ※ GUI で進める場合は、以下の①〜⑤を順に操作し、最後に本ファイル末尾の Step 6（SQL 継続運用デモ）へ戻ってください。
  ※ 操作前に Snowsight 左下のロールを TB_DATA_ENGINEER へ切り替えてください。

----------------------------------------------------------------------------------------------------
  ① Semantic View 作成 ＋ Analyst Playground（Workspaces » + Add new » Semantic view）
----------------------------------------------------------------------------------------------------
  [操作手順]
    1. 左ナビ Workspaces → `+ Add new` » `Semantic view`
    2. ファイル名に `tokyo_voice_sales_sv.sv.yaml`（拡張子 .sv.yaml を消さない）を入力して Enter
    3. `Create with CoCo` をクリック（初回質問カードが出たら `Cancel` で閉じる）
    4. 右側の CoCo チャットへ以下の仕様プロンプトをそのまま送信（途中で Allow / Keep all 承認をクリック）

  [CoCo 送信プロンプト：Semantic View 生成]
ロール TB_DATA_ENGINEER、ウェアハウス TB_DE_WH を使用して、以下の仕様どおりに Semantic View（ファイル: tokyo_voice_sales_sv.sv.yaml）を作成・検証してください。
デプロイ先データベース・スキーマは TB_101.SEMANTIC_LAYER、Semantic View 名は TOKYO_VOICE_SALES_SV とします（デプロイ実行は後で私が画面から行います）。

■ ビュー全体の Comment (description)
4-2 Step2: 東京 顧客の声 × 売上・運営パフォーマンスの公式指標（Metrics）・シノニム（Synonyms）定義

■ ベーステーブル / Logical Table
- ベーステーブル: TB_101.ANALYTICS.TOKYO_VOICE_X_SALES（PRIMARY KEY: review_id）
- Logical Table 名: rv
- Synonyms: レビュー, 口コミ, 顧客の声, reviews
- Comment: 東京 2022H2 の顧客レビュー（日本語統一・PIIマスク・AIタグ付与済み）と注文・トラック・オーナー・顧客LTVの統合テーブル

■ FACTS（以下の5件のみ）
1. order_total = order_total_usd / Comment: 注文金額(USD)
2. customer_ltv = lifetime_ltv_usd / Comment: 顧客の累計購入額(USD)
3. complaint_flag = IFF(is_complaint, 1, 0) / Comment: クレーム判定フラグ(1/0)
4. at_risk_ltv = IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0) / Comment: クレーム顧客の累計LTV(USD)
5. churned_complaint_flag = IFF(is_complaint AND is_churned_after_review, 1, 0) / Comment: クレーム後離反フラグ(1/0)

■ DIMENSIONS（以下の9件のみ。REVIEW_RAW / REVIEW_JA / REDACTED_REVIEW_JA などレビュー本文列やその他の不要な列は含めないこと）
1. franchise_owner = franchise_owner / Synonyms: オーナー, フランチャイズオーナー, 店長, owner / Comment: フランチャイズオーナー名（直営は Corporate (HQ)）
2. franchise_id = franchise_id / Synonyms: FC番号, フランチャイズID
3. truck_brand_name = truck_brand_name / Synonyms: ブランド, トラックブランド, brand
4. vehicle_type = vehicle_type / Synonyms: 車両タイプ, 車両, EV / Comment: EV または 非EV
5. shift_band = shift_band / Synonyms: シフト, シフト帯, 時間帯 / Comment: 朝〜昼 または 夕方〜夜
6. category = category / Synonyms: クレームカテゴリ, 話題カテゴリ, 課題カテゴリ, 課題 / Comment: AI_CLASSIFY が付与した話題5カテゴリ（Food Quality / Wait Time / Staff Service / Hygiene & Equipment / Pricing）
7. is_vip = is_vip / Synonyms: VIP, 優良顧客 / Comment: 東京累計LTV上位10%のVIP顧客フラグ
8. review_date = review_date / Synonyms: 日付, レビュー日
9. review_month = DATE_TRUNC('month', review_date) / Synonyms: 月, レビュー月

■ METRICS（以下の6件）
1. review_count = COUNT(rv.review_id) / Synonyms: レビュー件数, 件数
2. complaint_count = SUM(rv.complaint_flag) / Synonyms: クレーム件数, 不満件数
3. complaint_rate_pct = ROUND(SUM(rv.complaint_flag) * 100.0 / COUNT(rv.review_id), 1) / Synonyms: クレーム率, 不満率 / Comment: クレーム件数 ÷ レビュー件数 (%)
4. at_risk_ltv_usd = ROUND(SUM(rv.at_risk_ltv), 0) / Synonyms: リスクLTV, 失うかもしれない売上, at risk ltv / Comment: クレームを書いた顧客の累計LTV合計(USD)
5. churned_after_complaint = SUM(rv.churned_complaint_flag) / Synonyms: 離反顧客数, クレーム後離反数 / Comment: クレーム後に再来店していない顧客数
6. total_sales_usd = ROUND(SUM(rv.order_total), 0) / Synonyms: 売上, 注文売上合計

■ Custom instructions（SQL generation instructions / AI_SQL_GENERATION）
- ランキングや比較では、特に指定がない限りリスクLTV（at_risk_ltv_usd）またはクレーム率（complaint_rate_pct）の降順で並べること。
- シフト帯の値は '朝〜昼' または '夕方〜夜'、車両タイプの値は 'EV' または '非EV' を使用すること。
- 個別の口コミ本文（具体的な発言内容）は本 Semantic View に含まれないため、Cortex Search の利用を案内すること。

バリデーションエラーが 0 件になるように確認してください。

  [初回 Deploy ＆ Visual GUI 手動編集体験]
    5. Semantic Studio 右上のロール／ウェアハウスを `TB_DATA_ENGINEER` / `TB_DE_WH` に設定し、
       `Deploy` → Target name: `prod`、Location: `TB_101.SEMANTIC_LAYER` で初回デプロイ
    6. Visual タブで `Logical tables » RV » Metrics » AT_RISK_LTV_USD` の編集アイコンをクリック
    7. `Synonyms (optional)` の末尾に以下を追記して保存（✓）→ `Deploy changes` → diff プレビューを確認して再 `Deploy`:

, 潜在損失額

  [Analyst Playground 動作確認（Semantic Studio 右ペイン `Playground` タブ）]
    8. 右ペインの `Playground` タブを開き、4-1 Step 3-c の手動山場 SQL が自動生成・完全再現されるか以下を質問:

オーナー別・車両タイプ別・シフト帯別に、レビュー件数、クレーム率、クレーム後離反顧客数、潜在損失額（リスクLTV）を上位順で教えて

    ★ 確認: `SEMANTIC_VIEW(...)` SQL が自動生成され、`Edward Clark / 非EV / 夕方〜夜 / 60 / 80.0 / 24 / 136704` が一致すること。

----------------------------------------------------------------------------------------------------
  ② Cortex Search 作成 ＋ Search Playground（左ナビ `AI` ホバー » `Search` » `Create`）
----------------------------------------------------------------------------------------------------
  [ウィザード設定値（実用ミニマル 5 列構成）]
    - Step 1 (New service)          : Role=`TB_DATA_ENGINEER` / Warehouse=`TB_DE_WH` / Schema=`TB_101.ANALYTICS` / Name=`TOKYO_REVIEW_SEARCH`
    - Step 2 (Select data)          : `TB_101 » ANALYTICS » Tables » TOKYO_VOICE_X_SALES`
    - Step 3 (Select search column) : `REDACTED_REVIEW_JA`（1列）
    - Step 4 (Select attributes)    : `FRANCHISE_OWNER`, `SHIFT_BAND`（2列のみ）
    - Step 5 (Select columns)       : `REVIEW_ID`, `TRUCK_BRAND_NAME` を追加（計5列のみ）
    - Step 6 (Configure indexing)   : Target lag=`1 hours` / Embedding model=`snowflake-arctic-embed-l-v2.0`（※既定の英語モデル m-v1.5 から必ず変更）→ `Create`

  [Search Playground 動作確認（作成後の詳細画面右上 `▶ Playground`）]
    - 検索①（夜間ワンオペクレームの検索）:
夜の時間帯にワンオペで20分以上待たされ、料理がぬるくなっていた

    - 検索②（PII 保護の検証 — [NAME] / [PHONE_NUMBER] / [EMAIL] のまま返ることを確認）:
返金してほしいので連絡ください

----------------------------------------------------------------------------------------------------
  ③ Cortex Agent 作成 ＋ Preview ＆ CoWork 公開（左ナビ `AI` クリック » `Agent Studio` » `Create agent`）
----------------------------------------------------------------------------------------------------
  [Create agent ダイアログ]
    - Database and schema : `TB_101.SEMANTIC_LAYER`
    - Agent object name   : `TOKYO_VOICE_BI_AGENT`
    - Display name（※自動コピーされた文字列を消してから上書き入力）:
東京 フードトラック運営 壁打ちパートナー

  [Configuration » General]
    - Description:
公式数値(Semantic View)と一次証言(Cortex Search)を根拠に店長と壁打ちする東京フードトラック運営パートナー

    - Example questions（+ Add question で登録）:
      1)
Edward Clark の夜シフトと Laura Perez（EV）の夜シフトは何が決定的に違うのか、数値と実際の口コミ3件を引用して整理してください。
      2)
来週から Edward Clark の夜シフトを2名体制に増員する予定です。口コミを見る限り、増員だけでは解決しなさそうなリスクや、先に手をつけるべきブランド・現場作業はありますか？
      3)
効果測定ダッシュボードで今後どこまで改善すれば成功と見るべきか目安を一緒に考えたいです。あわせて、クレーム後に離反した VIP 顧客へ打てる現実的なリカバリー策を3案、メリットと注意点つきで壁打ちさせてください。

  [Configuration » Instructions]
    - Model: `Auto`
    - Orchestration instructions:
件数・クレーム率・リスクLTV・離反顧客数などの数値集計は必ず VOICE_SALES_ANALYST を使用して Semantic View の公式定義どおりに算出し、現場で起きている具体的な事象・不満や称賛の理由は必ず REVIEW_SEARCH で実際の口コミ本文を検索して裏取りしてください。比較・原因分析・施策の壁打ちを求められた場合は、推測で答えずに必ず両方のツールを組み合わせて回答してください。

    - Response instructions:
Tasty Bytes 東京エリアの店長・運営責任者の壁打ちパートナーとして、日本語で簡潔かつ実践的に回答してください。一般論で原因を推測・捏造せず、必ず確認できた実数値（指標名付き）と実際の口コミ本文（review_id を明記した引用）だけを根拠にしてください。データから確認できない点は『データからは確認できません』と正直に伝えてください。施策の相談を受けたときは、①データから見える事実（数値＋顧客の声）、②見落としやすいリスクやトレードオフ、③次に現場で検討・判断すべき問いや選択肢、の順で壁打ちしやすい形に整理してください。

  [Configuration » Tools]
    - Query structured data » `+ Add semantic view`:
        Database / Schema : `TB_101` » `SEMANTIC_LAYER`
        Semantic view     : `TOKYO_VOICE_SALES_SV`
        Name              : `VOICE_SALES_ANALYST`
        Warehouse         : `Custom` → `TB_CORTEX_WH`
        Description       :
オーナー・ブランド・車両タイプ(EV/非EV)・シフト帯・月別のレビュー件数、クレーム率、リスクLTV、クレーム後離反顧客数、売上を公式定義どおりに集計するツール（数値の裏取り用）

    - Search documents and unstructured data » `+ Add search service`:
        Search service    : `TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH`
        Name              : `REVIEW_SEARCH`
        ID column         : `REVIEW_ID`（※SQL版サービスの場合は `REVIEW_KEY`）
        Title column      : `TRUCK_BRAND_NAME`
        Description       :
日本語統一・PIIマスク済みの顧客レビュー本文を検索するツール（一次証言の裏取り用）。franchise_owner, shift_band でフィルタ絞り込みが可能

  [保存・Preview 確認・CoWork 公開]
    1. 右上 `Save` をクリックして `Saved` を確認
    2. `Preview` タブで登録した Example question 1 を実行し、数値＋口コミ引用の両ツール呼び出しを確認
    3. 右上 `Publish` → 確定
    4. ヘッダーの `+ Add to Snowflake CoWork` → `Add agent`（SQL なしで CoWork へ登録完了）

----------------------------------------------------------------------------------------------------
  ④ Dashboard 2.0 作成 ＆ Artifact 公開（Workspaces » + Add new » Dashboard）
----------------------------------------------------------------------------------------------------
  [操作手順]
    1. 左ナビ Workspaces → `+ Add new` » `Dashboard`
    2. ファイル名に `tokyo_foodtruck_dashboard.dash`（拡張子 .dash を消さない）を入力して Enter
       → 右側に CoCo（`/dashboard`）が自動起動するので、初期化完了後に以下プロンプトを送信

  [CoCo 送信プロンプト：効果測定ダッシュボード生成（Chart Actions 含む）]
tb_data_engineer ロールと tb_de_wh ウェアハウスを使ってください。
ワークスペース直下に `tokyo_foodtruck_dashboard.dash` という Dashboard 2.0 ファイルを作成してください。
データソースは TB_101.SEMANTIC_LAYER.TOKYO_VOICE_SALES_SV（クレーム明細テーブルのみ TB_101.ANALYTICS.TOKYO_VOICE_X_SALES）を使い、店長・運営チーム向けの「東京 フードトラック 効果測定ダッシュボード」を作成してください。

構成:
- スコアカード4枚: クレーム率 / リスクLTV / 離反顧客数 / レビュー件数
- 横棒グラフ: オーナー × シフト帯別 リスクLTV 上位ランキング（車両タイプで色分け）。この横棒グラフをクリックしたら、他のタイル・月別推移・クレーム明細が連動して絞り込まれるように Chart Actions（クリック連動フィルタ）も設定してください。
- 積み上げ棒グラフ: 月別（review_month）× カテゴリ別（category）のクレーム件数推移
- グループ棒グラフ: ブランド × シフト帯別 クレーム率
- 明細テーブル: クレーム明細（LTV順・franchise_owner, shift_band, category, lifetime_ltv_usd, 日本語統一＆PIIマスク済みの redacted_review_ja 列を表示）
- 共通フィルタ: FRANCHISE_OWNER、SHIFT_BAND

すべて実際にクエリがエラーなく通ることを確認してください。
事前確認や計画の承認待ちは不要です。このまま一気に `tokyo_foodtruck_dashboard.dash` の作成・検証まで完了してください。

  [仕上げ]
    3. ダッシュボード右上のロール／ウェアハウスを `TB_DATA_ENGINEER` / `TB_DE_WH` に設定して `▶ Run`
    4. 右上 `Publish artifact` → `Publish` で CoWork Artifacts へ公開（必要に応じロールへ Share）

----------------------------------------------------------------------------------------------------
  ⑤ Snowflake CoWork で店長体験（左ナビ `AI` ホバー » `Snowflake CoWork`）
----------------------------------------------------------------------------------------------------
  [操作手順]
    1. CoWork 左メニュー `Artifacts` → 「東京 フードトラック 効果測定ダッシュボード」を開く
    2. リスクLTV 横棒グラフをクリックして Chart Actions 連動（他タイル・PIIマスク済みクレーム明細の絞り込み）を確認
    3. 画面遷移せず、そのままダッシュボード画面下部の `Ask a follow-up about this dashboard` で
       エージェントを `東京 フードトラック運営 壁打ちパートナー` に切り替え、以下を質問:

  [Turn 1（メイン体験：数値 × 生の声の同時裏取り）]
このダッシュボードで見えた Edward Clark の夜シフトと、Laura Perez（EV）の夜シフトは何が決定的に違うのか、数値と実際の口コミ3件を引用して整理してください。

  [Turn 2（任意・深掘り壁打ち）]
来週から Edward Clark の夜シフトを2名体制に増員する予定です。口コミを見る限り、増員だけでは解決しなさそうなリスクや、先に手をつけるべきブランド・現場作業はありますか？

  [Turn 3（任意・リカバリー策壁打ち）]
効果測定ダッシュボードで今後どこまで改善すれば成功と見るべきか目安を一緒に考えたいです。あわせて、クレーム後に離反した VIP 顧客へ打てる現実的なリカバリー策を3案、メリットと注意点つきで壁打ちさせてください。

----------------------------------------------------------------------------------------------------
  ⑥ 締め：継続運用デモ（本ファイル末尾 Step 6 の SQL を実行）
----------------------------------------------------------------------------------------------------
  Workspaces の SQL ファイルへ戻り、本ファイル最下部の Step 6（CREATE AI FUNCTION enrich_truck_review ＋
  11月新着レビュー3件の1行タグ付け）を実行して完了！
==================================================================================================*/

-- ============================================================
-- 0. セッションの初期設定
-- ============================================================

-- 4-1 と同じロール・データベース・ウェアハウスを設定
USE ROLE tb_data_engineer;
USE DATABASE tb_101;
USE WAREHOUSE tb_de_wh;

-- クエリ履歴から本ハンズオンの実行を識別するためのタグを設定
ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1,"minor":8},"attributes":{"is_quickstart":1,"source":"tastybytes","vignette":"cortex_ai_production_4_2"}}';


-- ============================================================
-- 1. [前半①] Cortex Search — 壁打ちエージェント用の「レビュー検索 RAG」を作る
-- ============================================================
-- まず、壁打ちエージェントが一般論で憶測せず「実際のお客さんの声（一次証言）」を
-- 根拠に答えられるよう、ハイブリッド検索サービス（ベクトル検索＋キーワード検索＋再ランキング）を作成する。
-- ポイント:
--   • ON 列には 4-1 で作成した日本語統一・PIIマスク済みの redacted_review_ja を指定
--     → 元英語レビューも日本語で検索でき、エージェントが引用しても個人情報が漏れない
--   • PRIMARY KEY には VARCHAR 型が必要なため TO_VARCHAR(review_id) AS review_key を指定
--   • ATTRIBUTES に 4-1 で付与した AI タグ（is_complaint, category）と構造化属性を指定
--     → 「EV 夜の称賛」「非EV 夜のクレーム」など条件を絞った検索が可能になる
--   • 所有ロール（tb_data_engineer）で作成するため、元テーブルの CHANGE_TRACKING は Snowflake が自動で有効化する

CREATE OR REPLACE CORTEX SEARCH SERVICE tb_101.analytics.tokyo_review_search
  ON redacted_review_ja
  PRIMARY KEY (review_key)
  ATTRIBUTES is_complaint, category, franchise_owner, shift_band, vehicle_type, truck_brand_name, is_vip
  WAREHOUSE = tb_de_wh
  TARGET_LAG = '1 hour'
  EMBEDDING_MODEL = 'snowflake-arctic-embed-l-v2.0'
  COMMENT = '4-2 Step1: 壁打ちエージェント用レビュー検索 RAG（日本語統一・PIIマスク済み本文 + AIタグ/構造化属性フィルタ）'
AS (
  SELECT
      TO_VARCHAR(review_id) AS review_key,
      review_id,
      redacted_review_ja,
      is_complaint,
      category,
      franchise_owner,
      shift_band,
      vehicle_type,
      truck_brand_name,
      is_vip
  FROM tb_101.analytics.tokyo_voice_x_sales
);

-- [1-a] フィルタなしのハイブリッド検索 — 意図に合うクレームが上位に集まることを確認する
SELECT
    value:review_id::INT             AS review_id,
    value:truck_brand_name::STRING   AS truck_brand_name,
    value:franchise_owner::STRING    AS franchise_owner,
    value:shift_band::STRING         AS shift_band,
    value:is_complaint::BOOLEAN      AS is_complaint,
    value:category::STRING           AS category,
    value:redacted_review_ja::STRING AS review_ja
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "夜の時間帯にワンオペで20分以上待たされ、料理がぬるくなっていた",
                "columns": ["review_id", "truck_brand_name", "franchise_owner", "shift_band", "is_complaint", "category", "redacted_review_ja"],
                "limit": 5
            }$$
        )
    ):results
));

-- [1-b] 中立な検索文「夜の時間帯の提供スピードとスタッフの対応」に対し、属性フィルタを切り替えて比較
--       ① EV トラック × 夕方〜夜（複数名体制・迅速提供への称賛が集まる）
SELECT
    value:review_id::INT             AS review_id,
    value:franchise_owner::STRING    AS franchise_owner,
    value:vehicle_type::STRING       AS vehicle_type,
    value:is_complaint::BOOLEAN      AS is_complaint,
    value:category::STRING           AS category,
    value:redacted_review_ja::STRING AS review_ja
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "夜の時間帯の提供スピードとスタッフの対応",
                "columns": ["review_id", "franchise_owner", "vehicle_type", "is_complaint", "category", "redacted_review_ja"],
                "filter": {"@and": [{"@eq": {"vehicle_type": "EV"}}, {"@eq": {"shift_band": "夕方〜夜"}}]},
                "limit": 5
            }$$
        )
    ):results
));

--       ② 非EV トラック × 夕方〜夜 × AIタグ is_complaint = true（ワンオペ・待ち時間・接客の不満が集まる）
SELECT
    value:review_id::INT             AS review_id,
    value:franchise_owner::STRING    AS franchise_owner,
    value:vehicle_type::STRING       AS vehicle_type,
    value:is_complaint::BOOLEAN      AS is_complaint,
    value:category::STRING           AS category,
    value:redacted_review_ja::STRING AS review_ja
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "夜の時間帯の提供スピードとスタッフの対応",
                "columns": ["review_id", "franchise_owner", "vehicle_type", "is_complaint", "category", "redacted_review_ja"],
                "filter": {"@and": [{"@eq": {"vehicle_type": "非EV"}}, {"@eq": {"shift_band": "夕方〜夜"}}, {"@eq": {"is_complaint": true}}]},
                "limit": 5
            }$$
        )
    ):results
));

-- [1-c] PII 保護の検証：「返金してほしいので連絡ください」で検索しても [NAME] [PHONE_NUMBER] [EMAIL] のまま返る
SELECT
    value:review_id::INT             AS review_id,
    value:franchise_owner::STRING    AS franchise_owner,
    value:redacted_review_ja::STRING AS redacted_review_ja
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "返金してほしいので連絡ください",
                "columns": ["review_id", "franchise_owner", "redacted_review_ja"],
                "limit": 3
            }$$
        )
    ):results
));


-- ============================================================
-- 2. [前半②] Semantic View — 決められた指標（Metrics）とシノニム（Synonyms）を定義する
-- ============================================================
-- 次に、エージェントが「数値のハルシネーションや計算ミス」を起こさず、決められた業務定義どおりに
-- 答えられるよう Semantic View を作成する。
-- ポイント:
--   • 4-1 Step 3-c で SQL に手書きしていた計算式（例: SUM(IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0))）を
--     METRICS（at_risk_ltv_usd / complaint_rate_pct / churned_after_complaint）として一度だけ登録する
--   • 店長が普段使う言い換え（「失うかもしれない売上」「時間帯」「オーナー」等）を SYNONYMS に登録し、
--     自然言語の質問を Cortex Analyst がブレなく正確な SQL に変換できるようにする
--   • ここで登録した指標定義は、後半（Step 4）の効果測定ダッシュボードの集計タイルでもそのまま使い回せる

CREATE OR REPLACE SEMANTIC VIEW tb_101.semantic_layer.tokyo_voice_sales_sv
  TABLES (
    rv AS tb_101.analytics.tokyo_voice_x_sales PRIMARY KEY (review_id)
      WITH SYNONYMS = ('レビュー', '口コミ', '顧客の声', 'reviews')
      COMMENT = '東京 2022H2 の顧客レビュー（日本語統一・PIIマスク・AIタグ付与済み）と注文・トラック・オーナー・顧客LTVの統合テーブル'
  )
  FACTS (
    rv.order_total            AS order_total_usd COMMENT = '注文金額(USD)',
    rv.customer_ltv           AS lifetime_ltv_usd COMMENT = '顧客の累計購入額(USD)',
    rv.complaint_flag         AS IFF(is_complaint, 1, 0) COMMENT = 'クレーム判定フラグ(1/0)',
    rv.at_risk_ltv            AS IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0) COMMENT = 'クレーム顧客の累計LTV(USD)',
    rv.churned_complaint_flag AS IFF(is_complaint AND is_churned_after_review, 1, 0) COMMENT = 'クレーム後離反フラグ(1/0)'
  )
  DIMENSIONS (
    rv.franchise_owner  AS franchise_owner WITH SYNONYMS = ('オーナー', 'フランチャイズオーナー', '店長', 'owner')
                        COMMENT = 'フランチャイズオーナー名（直営は Corporate (HQ)）',
    rv.franchise_id     AS franchise_id WITH SYNONYMS = ('FC番号', 'フランチャイズID'),
    rv.truck_brand_name AS truck_brand_name WITH SYNONYMS = ('ブランド', 'トラックブランド', 'brand'),
    rv.vehicle_type     AS vehicle_type WITH SYNONYMS = ('車両タイプ', '車両', 'EV')
                        COMMENT = 'EV または 非EV',
    rv.shift_band       AS shift_band WITH SYNONYMS = ('シフト', 'シフト帯', '時間帯')
                        COMMENT = '朝〜昼 または 夕方〜夜',
    rv.category         AS category WITH SYNONYMS = ('クレームカテゴリ', '話題カテゴリ', '課題カテゴリ', '課題')
                        COMMENT = 'AI_CLASSIFY が付与した話題5カテゴリ（Food Quality / Wait Time / Staff Service / Hygiene & Equipment / Pricing）',
    rv.is_vip           AS is_vip WITH SYNONYMS = ('VIP', '優良顧客')
                        COMMENT = '東京累計LTV上位10%のVIP顧客フラグ',
    rv.review_date      AS review_date WITH SYNONYMS = ('日付', 'レビュー日'),
    rv.review_month     AS DATE_TRUNC('month', review_date) WITH SYNONYMS = ('月', 'レビュー月')
  )
  METRICS (
    rv.review_count            AS COUNT(rv.review_id) WITH SYNONYMS = ('レビュー件数', '件数'),
    rv.complaint_count         AS SUM(rv.complaint_flag) WITH SYNONYMS = ('クレーム件数', '不満件数'),
    rv.complaint_rate_pct      AS ROUND(SUM(rv.complaint_flag) * 100.0 / COUNT(rv.review_id), 1)
                               WITH SYNONYMS = ('クレーム率', '不満率')
                               COMMENT = 'クレーム件数 ÷ レビュー件数 (%)',
    rv.at_risk_ltv_usd         AS ROUND(SUM(rv.at_risk_ltv), 0)
                               WITH SYNONYMS = ('リスクLTV', '失うかもしれない売上', 'at risk ltv')
                               COMMENT = 'クレームを書いた顧客の累計LTV合計(USD)',
    rv.churned_after_complaint AS SUM(rv.churned_complaint_flag)
                               WITH SYNONYMS = ('離反顧客数', 'クレーム後離反数')
                               COMMENT = 'クレーム後に再来店していない顧客数',
    rv.total_sales_usd         AS ROUND(SUM(rv.order_total), 0)
                               WITH SYNONYMS = ('売上', '注文売上合計')
  )
  COMMENT = '4-2 Step2: 東京 顧客の声 × 売上・運営パフォーマンスの公式指標（Metrics）・シノニム（Synonyms）定義'
  AI_SQL_GENERATION $$
- ランキングや比較では、特に指定がない限りリスクLTV（at_risk_ltv_usd）またはクレーム率（complaint_rate_pct）の降順で並べること。
- シフト帯の値は '朝〜昼' または '夕方〜夜'、車両タイプの値は 'EV' または '非EV' を使用すること。
- 個別の口コミ本文（具体的な発言内容）は本 Semantic View に含まれないため、Cortex Search の利用を案内すること。
$$;

-- 複雑な計算式（SUM(IFF(...)) 等）を一切書かず、登録した指標名だけで 4-1 Step 3-c と完全一致する数値が出ることを確認
SELECT *
FROM SEMANTIC_VIEW(
    tb_101.semantic_layer.tokyo_voice_sales_sv
    DIMENSIONS rv.franchise_owner, rv.vehicle_type, rv.shift_band
    METRICS rv.review_count, rv.complaint_rate_pct, rv.at_risk_ltv_usd, rv.churned_after_complaint
)
ORDER BY at_risk_ltv_usd DESC
LIMIT 8;

/*--------------------------------------------------------------------------------------------------
 【補足：Cortex Analyst の役割（任意確認）】
  • 構造化集計（例：「オーナー別・シフト帯別のクレーム率とリスクLTVを教えて」）
      → Semantic View の Metrics / Synonyms を使って正確な SQL を自動生成し、即答できる。
  • 非構造化本文（例：「Edward Clark の夜シフトのお客さんは具体的に何に怒っている？」）
      → 本文列は Semantic View にないため答えられない（＝Step 1 の Cortex Search の出番）。
  次の Step 3 で、この2つの部品を1つの Cortex Agent に束ねる！
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- 3. [前半③] Cortex Agent — RAG × 公式指標を束ねて「壁打ちパートナー」を登録する
-- ============================================================
-- Step 1 の RAG（REVIEW_SEARCH）と Step 2 の公式指標（VOICE_SALES_ANALYST）を1つのエージェントに統合し、
-- 店長・現場責任者が CoWork から気軽に壁打ちできるよう Snowflake Intelligence に登録する。
-- ポイント:
--   • instructions.response に「一般論で推測せず、実数値＋review_id 付きの口コミ引用を根拠にし、
--     見落としやすいリスクや次に判断すべき問いを返す」壁打ちパートナーとしての振る舞いを定義する
--   • 実際の対話確認は、後半（Step 5）で共有ダッシュボードとあわせて CoWork 上で行う

CREATE OR REPLACE AGENT tb_101.semantic_layer.tokyo_voice_bi_agent
  COMMENT = '4-2 Step3: 公式数値(Semantic View)と一次証言(Cortex Search)を根拠に店長と壁打ちする 東京 フードトラック運営パートナー'
  PROFILE = '{"display_name": "東京 フードトラック運営 壁打ちパートナー", "color": "blue"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto

  instructions:
    response: "Tasty Bytes 東京エリアの店長・運営責任者の壁打ちパートナーとして、日本語で簡潔かつ実践的に回答してください。一般論で原因を推測・捏造せず、必ず確認できた実数値（指標名付き）と実際の口コミ本文（review_id を明記した引用）だけを根拠にしてください。データから確認できない点は『データからは確認できません』と正直に伝えてください。施策の相談を受けたときは、①データから見える事実（数値＋顧客の声）、②見落としやすいリスクやトレードオフ、③次に現場で検討・判断すべき問いや選択肢、の順で壁打ちしやすい形に整理してください。"
    orchestration: "件数・クレーム率・リスクLTV・離反顧客数などの数値集計は必ず VOICE_SALES_ANALYST を使用して Semantic View の公式定義どおりに算出し、現場で起きている具体的な事象・不満や称賛の理由は必ず REVIEW_SEARCH で実際の口コミ本文を検索して裏取りしてください。比較・原因分析・施策の壁打ちを求められた場合は、推測で答えずに必ず両方のツールを組み合わせて回答してください。"
    sample_questions:
      - question: "共有ダッシュボードで見えた Edward Clark の夜シフトと、Laura Perez（EV）の夜シフトは何が決定的に違うのか、数値と実際の口コミ3件を引用して整理してください。"
      - question: "来週から Edward Clark の夜シフトを2名体制に増員する予定です。口コミを見る限り、増員だけでは解決しなさそうなリスクや、先に手をつけるべきブランド・現場作業はありますか？"
      - question: "効果測定ダッシュボードで今後どこまで改善すれば成功と見るべきか目安を一緒に考えたいです。あわせて、クレーム後に離反した VIP 顧客へ打てる現実的なリカバリー策を3案、メリットと注意点つきで壁打ちさせてください。"

  tools:
    - tool_spec:
        type: "cortex_analyst_text_to_sql"
        name: "VOICE_SALES_ANALYST"
        description: "オーナー・ブランド・車両タイプ(EV/非EV)・シフト帯・月別のレビュー件数、クレーム率、リスクLTV、クレーム後離反顧客数、売上を公式定義どおりに集計するツール（数値の裏取り用）"
    - tool_spec:
        type: "cortex_search"
        name: "REVIEW_SEARCH"
        description: "日本語統一・PIIマスク済みの顧客レビュー本文を検索するツール（一次証言の裏取り用）。is_complaint, franchise_owner, shift_band, vehicle_type, category, truck_brand_name, is_vip でフィルタ絞り込みが可能"

  tool_resources:
    VOICE_SALES_ANALYST:
      semantic_view: "TB_101.SEMANTIC_LAYER.TOKYO_VOICE_SALES_SV"
      execution_environment:
        type: "warehouse"
        warehouse: "TB_CORTEX_WH"
    REVIEW_SEARCH:
      search_service: "TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH"
      max_results: 6
      id_column: "REVIEW_KEY"
      title_column: "TRUCK_BRAND_NAME"
  $$;

-- CoWork（Snowflake Intelligence）から全ロールで開けるよう権限付与・登録（setup.sql で MODIFY 権限付与済み）
GRANT USAGE ON AGENT tb_101.semantic_layer.tokyo_voice_bi_agent TO ROLE PUBLIC;

ALTER SNOWFLAKE INTELLIGENCE SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT
  ADD AGENT tb_101.semantic_layer.tokyo_voice_bi_agent;

-- 登録確認（これで前半の「壁打ちエージェント作成」は完了！）
SHOW AGENTS IN SCHEMA tb_101.semantic_layer;


-- ============================================================
-- 4. [後半①] Dashboard 2.0 — 効果測定ダッシュボードを作成し、Artifact で店長へ共有する
-- ============================================================
/*--------------------------------------------------------------------------------------------------
 【4-1 の HTML レポート と 4-2 の Dashboard 2.0（Artifact）の使い分け】
  • 4-1 HTML レポート（伝える）       : 今回の異常を役員へ報告し、対策を決めるための1回限りの静的スナップショット
  • 4-2 Dashboard 2.0（見張る・配る） : 施策後の推移や別オーナーの異変を継続監視するライブ BI。
                                        完成後に Artifact 化してロール共有すると、店長たちが CoWork / Snowsight から
                                        自分の権限（Caller's Rights）で最新データを安全に確認できる。

 【ポイント：Semantic View の再利用（必須ではないが便利に使い回せる）】
  Dashboard 2.0 自体は通常のテーブルやビューからでも作成できる（実際、下のクレーム明細表はベーステーブル
  TOKYO_VOICE_X_SALES を直接参照する）。一方、スコアカードやグラフの集計タイルでは、前半（Step 2）で
  エージェント用に定義した Semantic View（TOKYO_VOICE_SALES_SV）をそのまま再利用できるため、
  複雑な計算式を書き直す必要がなく、エージェントと同じ公式数値で効果測定できる。

 【ハンズオン手順：CoCo で生成 → Chart Actions 追加 → Artifact 共有】
  1. Snowsight Workspaces で `+ Add New » Dashboard`（または CoCo チャットで `/dashboard`）を開く
  2. 以下のプロンプトを送信して、全オーナー・全ブランドを継続監視できる効果測定ダッシュボードを生成する:

tb_data_engineer ロールと tb_de_wh ウェアハウスを使ってください。
TB_101.SEMANTIC_LAYER.TOKYO_VOICE_SALES_SV（クレーム明細テーブルのみ TB_101.ANALYTICS.TOKYO_VOICE_X_SALES）を使って、
店長・運営チーム向けの「東京 フードトラック 効果測定ダッシュボード」を作成してください。
各タイルには以下の監視意図を持たせてください:
- スコアカード4枚（全体の健康状態を一目で把握）: クレーム率 / リスクLTV / 離反顧客数 / レビュー件数
- 横棒グラフ（どのオーナーで異常が起きても自動で1位に浮かび上がる監視）: オーナー × シフト帯別 リスクLTV 上位ランキング（車両タイプで色分け）
- 積み上げ棒グラフ（施策前後の月別推移と課題種別の増減を監視）: 月別（review_month）× カテゴリ別（category）のクレーム件数（complaint_count）推移
- グループ棒グラフ（ブランド軸の異変も取りこぼさず検知）: ブランド × シフト帯別 クレーム率
- 明細テーブル（異変を見つけた瞬間に安全な一次データで生の声を確認）: クレーム明細（LTV順・課題カテゴリ category 列と日本語統一＆PIIマスク済みの redacted_review_ja 列を表示）
- 共通フィルタ（全体監視から任意の現場へ絞り込み）: FRANCHISE_OWNER、SHIFT_BAND

  3. 生成されたら続けてもう1ターン CoCo に指示し、クリック連動（Chart Actions）を追加する:
     「リスクLTVの横棒グラフをクリックしたら、他のタイル・月別推移・クレーム明細が連動して絞り込まれるように（Chart Actions）設定してください」

  4. 仕上げに、Workspaces のダッシュボード画面から Artifact を作成（Create Artifact）し、
     店長・チーム向けロールへ共有（Share）する → 発行されたリンクから CoWork で開けるようになる！
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- 5. [後半②] CoWork で店長体験 — 共有ダッシュボード × 壁打ちエージェントを使ってみる
-- ============================================================
/*--------------------------------------------------------------------------------------------------
 ここからは「作る側（データエンジニア）」から「使う側（店長・運営責任者）」に役割を切り替え、
 CoWork 上で今日作った 2 つの体験を続けて試す。

 【体験①：共有した効果測定ダッシュボード（Artifact）を CoWork で見る】
  1. Step 4 で共有した Dashboard Artifact を CoWork で開く
  2. リスクLTV 横棒グラフの「Edward Clark × 夕方〜夜」をクリックし、他タイル・月別推移・
     PIIマスク済みクレーム明細が一斉に絞り込まれること（Chart Actions）を確認する
  3. ダッシュボード下部のチャット欄から、気になるタイルについて自然な追質問も試してみる

 【体験②：前半で作った「東京 フードトラック運営 壁打ちパートナー」と壁打ちする】
  1. CoWork でエージェント「東京 フードトラック運営 壁打ちパートナー」を選択する
  2. ダッシュボードで見えた状況をもとに、次の 3 ターンを順番に投げて壁打ちを体験する:

  ▶ Turn 1（状況の解像度を上げる — 数値 × 生の声の同時裏取り）:
    「共有ダッシュボードで見えた Edward Clark の夜シフトと、Laura Perez（EV）の夜シフトは
      何が決定的に違うのか、数値と実際の口コミ3件を引用して整理してください。」

  ▶ Turn 2（施策の抜け漏れを壁打ちする — 増員だけで解けないリスクの確認）:
    「来週から Edward Clark の夜シフトを2名体制に増員する予定です。口コミを見る限り、
      増員だけでは解決しなさそうなリスクや、先に手をつけるべきブランド・現場作業はありますか？」

  ▶ Turn 3（効果測定の目安と次の一手を壁打ちする）:
    「効果測定ダッシュボードで今後どこまで改善すれば成功と見るべきか目安を一緒に考えたいです。
      あわせて、クレーム後に離反した VIP 顧客へ打てる現実的なリカバリー策を3案、
      メリットと注意点つきで壁打ちさせてください。」

  ★ 確認ポイント:
    • 数値は Step 2 の Semantic View（VOICE_SALES_ANALYST）から計算された公式値（ダッシュボードと一致）
    • 原因の根拠は Step 1 の Cortex Search（REVIEW_SEARCH）から引いた review_id 付きの一次証言（PII保護済）
    • 一般論の憶測ではなく、データに裏打ちされたトレードオフと次の判断軸が返ってくる
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- 6. [締め] 継続運用デモ — 施策後に届く新着レビューもカスタム AI 関数1行で自動反映する
-- ============================================================
-- 施策を打った翌月（11月）に新しいレビューが到着しても、毎回 AI_FILTER と AI_CLASSIFY を書き直す必要はない。
-- 日本語統一（AI_TRANSLATE）＋個人情報マスク（AI_REDACT）のあと、
-- 4-1 Appendix で紹介したカスタム AI 関数 enrich_truck_review(...) を1行呼ぶだけで同じ基準でタグ付けできる。
-- ※ 4-1 Appendix をスキップした場合でも動くよう IF NOT EXISTS で作成する

CREATE AI FUNCTION IF NOT EXISTS tb_101.analytics.enrich_truck_review(review_ja VARCHAR)
  RETURNS VARIANT
  COMMENT = '日本語・PIIマスク済みレビュー1件に対し、クレーム判定（AI_FILTER）と話題5カテゴリ（AI_CLASSIFY）を一括で返すカスタム AI 関数'
  AS $$
    OBJECT_CONSTRUCT(
      'is_complaint', AI_FILTER(
        PROMPT('このレビューは料理・待ち時間・接客・設備・価格などに対する不満やクレームを含みますか？ {0}', review_ja)
      ),
      'category', AI_CLASSIFY(
        review_ja,
        ['Food Quality', 'Wait Time', 'Staff Service', 'Hygiene & Equipment', 'Pricing']
      ):labels[0]::STRING
    )::VARIANT
  $$;

WITH incoming_november_reviews(review_id, language, review) AS (
    SELECT * FROM VALUES
        (300001, 'ja', '11月の夜8時ごろ、Tonkotsu Ramenを購入。相変わらずスープは濃厚で美味しいけど、またスタッフ一人で回していて15分待ち。返金確認のため 佐藤健太 090-1111-2222 まで連絡ください。'),
        (300002, 'en', 'Lunch rush at the Muji stop and the Combo Fried Rice was ready in three minutes. Smoky, light, and the electric truck was so quiet. Great value.'),
        (300003, 'ja', 'Lobster Mac & Cheese が$18はさすがに高い。量も少なめで、ロブスターの身もほんの少し。味は悪くないけどリピートはないかな。')
),
cleaned AS (
    SELECT
        review_id,
        language,
        -- 4-1 Step 1 と同じ前処理: 英語は日本語化し、連絡先は PII マスクして VARCHAR 文字列化する
        AI_REDACT(IFF(language = 'ja', review, AI_TRANSLATE(review, '', 'ja')))::VARCHAR AS redacted_review_ja
    FROM incoming_november_reviews
),
enriched AS (
    SELECT
        review_id,
        language,
        redacted_review_ja,
        -- カスタム AI 関数を1行で再利用
        tb_101.analytics.enrich_truck_review(redacted_review_ja) AS ai
    FROM cleaned
)
SELECT
    review_id,
    language,
    ai:is_complaint::BOOLEAN AS is_complaint,
    ai:category::STRING      AS category,
    redacted_review_ja
FROM enriched
ORDER BY review_id;

-- まとめ:
-- 施策後の新着レビューが到着しても、前処理（AI_TRANSLATE / AI_REDACT）＋カスタム AI 関数 enrich_truck_review で
-- 自動的に AI-Ready 化され、Cortex Search（TARGET_LAG で自動差分更新）と Semantic View を通じて、
-- 今日作った共有ダッシュボード（Artifact）と壁打ちエージェント（CoWork）へ作り直しなしで反映され続ける。
-- さらに精度評価や低コストモデルへの自動最適化を行いたい場合は、Cortex AI Function Studio
-- （AI_FUNCTION_EVALUATION / AI_FUNCTION_OPTIMIZATION）で関数の呼び出し口を変えずに改善を回せる。
