/***************************************************************************************************
Asset:        Zero to Snowflake - AI-Ready 統合データを検索・指標・BI・Agent・継続運用に展開する (4-2)
Version:      v6
Copyright(c): 2026 Snowflake Inc. All rights reserved.

ストーリー:
  4-1 で作成した AI-Ready 統合テーブル（TB_101.ANALYTICS.TOKYO_VOICE_X_SALES）と
  カスタム AI 関数（TB_101.ANALYTICS.ENRICH_TRUCK_REVIEW）を共通土台に、
  ① ハイブリッド検索（Cortex Search）、② 公式指標辞書（Semantic View ＋ Cortex Analyst）、
  ③ 定点モニタリング BI（Dashboard 2.0）、④ 構造化×非構造化を自律横断する Cortex Agent（CoWork）、
  ⑤ 翌月の新着レビューにも 4-1 のカスタム AI 関数をそのまま1行で適用する継続運用パターンまで構築する。

目次:
  0. セッションの初期設定
  1. Cortex Search Service      — AI_SIMILARITY の2つの壁をハイブリッド検索＋AIタグ属性で解消（日本語・PII保護付き）
  2. Semantic View & Analyst    — 構造化指標の公式辞書化と「答えられる質問 / 答えられない質問」の確認
  3. Dashboard 2.0 (.dash)      — 現場の定点モニタリング BI の生成と Chart Actions 連動
  4. Cortex Agent & CoWork      — Cortex Analyst × Cortex Search を自律連携させるエージェント構築
  5. 継続運用デモ               — 4-1 で作成したカスタム AI 関数を新着レビュー（日英・PII混在）へ1行で適用

前提条件:
  - setup.sql および scripts/vignette-4_1.sql 実行済み
  - TB_101.ANALYTICS.TOKYO_VOICE_X_SALES および TB_101.ANALYTICS.ENRICH_TRUCK_REVIEW が存在すること
***************************************************************************************************/

-- ============================================================
-- 0. セッションの初期設定
-- ============================================================

-- 4-1 と同じロール・データベース・ウェアハウスを設定
USE ROLE tb_data_engineer;
USE DATABASE tb_101;
USE WAREHOUSE tb_de_wh;

-- クエリ履歴から本ハンズオンの実行を識別するためのタグを設定
ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1,"minor":6},"attributes":{"is_quickstart":1,"source":"tastybytes","vignette":"cortex_ai_production_4_2"}}';


-- ============================================================
-- 1. Cortex Search — 日本語・PIIマスク済み本文 × AIタグ属性フィルタのハイブリッド検索
-- ============================================================
-- 4-1 Step 6 の AI_SIMILARITY で確認した「スケールの壁」と「評価の向きの壁」を解消する。
-- ポイント:
--   • ON 列には日本語統一・PIIマスク済みの redacted_review_ja を指定 → 元英語レビューも日本語で検索でき、個人情報も漏れない
--   • PRIMARY KEY には VARCHAR 型が必要なため TO_VARCHAR(review_id) AS review_key を指定
--   • ATTRIBUTES に 4-1 で付与した AI タグ（is_complaint, category）と構造化属性を指定
--   • 所有ロール（tb_data_engineer）で作成するため、元テーブルの CHANGE_TRACKING は Snowflake が自動で有効化する

CREATE OR REPLACE CORTEX SEARCH SERVICE tb_101.analytics.tokyo_review_search
  ON redacted_review_ja
  PRIMARY KEY (review_key)
  ATTRIBUTES is_complaint, category, franchise_owner, shift_band, vehicle_type, truck_brand_name, is_vip
  WAREHOUSE = tb_de_wh
  TARGET_LAG = '1 hour'
  EMBEDDING_MODEL = 'snowflake-arctic-embed-l-v2.0'
  COMMENT = '4-2 Step1: 東京レビュー検索（日本語統一・PIIマスク済み本文 + AIタグ/構造化属性フィルタ）'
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
      is_vip,
      key_issue_ja
  FROM tb_101.analytics.tokyo_voice_x_sales
);

-- [1-a] 4-1 Step 6（AI_SIMILARITY）と全く同じ検索文をフィルタなしで実行
--       → ベクトル検索＋キーワード検索＋再ランキングのハイブリッド検索により、
--         該当クレームが上位に集まることを確認する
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
-- 2. Semantic View ＋ Cortex Analyst — 構造化データ側の AI-Ready 化
-- ============================================================
-- 役割分担:
--   • Semantic View : クレーム率・リスクLTV・離反顧客数などの「指標とディメンションの公式辞書」
--   • Cortex Analyst: その公式辞書を読んで、自然言語の質問をブレのない正確な SQL に変換するエンジン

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
    rv.churned_complaint_flag AS IFF(is_complaint AND is_churned_after_review, 1, 0) COMMENT = 'クレーム後離反フラグ(1/0)',
    rv.food_ok_ops_ng_flag    AS IFF(
                                    is_complaint
                                    AND food_sentiment = 'positive'
                                    AND (wait_time_sentiment = 'negative' OR service_sentiment = 'negative'),
                                    1,
                                    0
                                 ) COMMENT = '料理は高評価だが待ち時間または接客が不満のフラグ(1/0)'
  )
  DIMENSIONS (
    rv.franchise_owner  AS franchise_owner WITH SYNONYMS = ('オーナー', 'フランチャイズオーナー', 'owner')
                        COMMENT = 'フランチャイズオーナー名（直営は Corporate (HQ)）',
    rv.franchise_id     AS franchise_id WITH SYNONYMS = ('FC番号', 'フランチャイズID'),
    rv.truck_brand_name AS truck_brand_name WITH SYNONYMS = ('ブランド', 'トラックブランド', 'brand'),
    rv.vehicle_type     AS vehicle_type WITH SYNONYMS = ('車両タイプ', '車両', 'EV')
                        COMMENT = 'EV または 非EV',
    rv.shift_band       AS shift_band WITH SYNONYMS = ('シフト', 'シフト帯', '時間帯')
                        COMMENT = '朝〜昼 または 夕方〜夜',
    rv.category         AS category WITH SYNONYMS = ('クレームカテゴリ', '課題カテゴリ', '課題')
                        COMMENT = 'AI_CLASSIFY が付与した課題カテゴリ（Food Quality / Wait Time / Staff Service / Hygiene & Equipment / Pricing / Positive）',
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
    rv.food_ok_ops_ng_count    AS SUM(rv.food_ok_ops_ng_flag)
                               WITH SYNONYMS = ('味は良いが運営が悪い件数', '味◎運営×件数'),
    rv.total_sales_usd         AS ROUND(SUM(rv.order_total), 0)
                               WITH SYNONYMS = ('売上', '注文売上合計')
  )
  COMMENT = '4-2 Step2: 東京 顧客の声 × 売上・運営パフォーマンスのガバナンスされた指標定義'
  AI_SQL_GENERATION $$
- ランキングや比較では、特に指定がない限りリスクLTV（at_risk_ltv_usd）またはクレーム率（complaint_rate_pct）の降順で並べること。
- シフト帯の値は '朝〜昼' または '夕方〜夜'、車両タイプの値は 'EV' または '非EV' を使用すること。
- 個別の口コミ本文（具体的な発言内容）は本 Semantic View には含まれないため、Cortex Search の利用を案内すること。
$$;

-- Semantic View を SQL から直接クエリし、4-1 Step 5-c の山場クエリと数値が完全一致することを確認
SELECT *
FROM SEMANTIC_VIEW(
    tb_101.semantic_layer.tokyo_voice_sales_sv
    DIMENSIONS rv.franchise_owner, rv.vehicle_type, rv.shift_band
    METRICS rv.review_count, rv.complaint_rate_pct, rv.at_risk_ltv_usd, rv.churned_after_complaint, rv.food_ok_ops_ng_count
)
ORDER BY at_risk_ltv_usd DESC
LIMIT 8;

/*--------------------------------------------------------------------------------------------------
 【Cortex Analyst の2問対比確認】（Snowsight の AI & ML » Cortex Analyst、または CoCo から確認）

  質問①（構造化集計 → 即答できる）:
    「オーナー別・シフト帯別のクレーム率とリスクLTVを教えて。リスクLTVが大きい順に」
    → SEMANTIC_VIEW(...) を使った正確な SQL が生成され、Edward Clark・夕方〜夜が突出している結果が返る。

  質問②（非構造化本文の深掘り → あえて答えられないことを確認）:
    「Edward Clark の夜シフトで怒っているお客さんは具体的に何と言っていますか？代表的な口コミを3つ教えて」
    → レビュー本文カラムが Semantic View に存在しないため「答えられない」と明確に返る。
    → 構造化集計は Cortex Analyst、本文検索は Cortex Search、両方を束ねるのが Step 4 の Cortex Agent！
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- 3. Dashboard 2.0 (.dash) — 現場の定点モニタリング BI
-- ============================================================
/*--------------------------------------------------------------------------------------------------
 【なぜ HTML レポートや Agent とは別に Dashboard 2.0 が必要か？】
  • 4-1 HTML レポート（伝える） : 今回の異常を役員へ報告し、来週の対策を決めるための1回限りの静的スナップショット
                                  （配布しやすく元テーブル権限も不要だが、データが更新されても数字は変わらない）
  • 4-2 Dashboard 2.0（見張る） : 「対策後に本当にクレーム率が下がったか」「別のオーナーで新たな異常が出ていないか」を
                                  チャットで聞かなくても朝開くだけで一目で気づける全体監視の計器盤
                                  （Semantic View をライブ SQL で参照するため定義がブレず、閲覧者のロール権限で制御される）
  • 4-2 Cortex Agent（深掘り）  : 計器盤で気づいた異常に対し、一般論の憶測を排して
                                  「公式の数値（Analyst）× 一次証言（Search）」で原因を裏取りする対話分析

 【ハンズオン体験：CoCo でゼロから生成 ＆ クリック連動（Chart Actions）を追加する】
  1. Workspaces で `+ Add New » Dashboard`（または CoCo チャットで `/dashboard`）を開く
  2. 以下のプロンプトを送信する（特定オーナー決め打ちにせず、全オーナー・全ブランドを継続監視できる構成にする）:

tb_data_engineer ロールと tb_de_wh ウェアハウスを使ってください。
TB_101.SEMANTIC_LAYER.TOKYO_VOICE_SALES_SV（明細表のみ TB_101.ANALYTICS.TOKYO_VOICE_X_SALES）を使って、
「東京 顧客の声 × 売上・運営パフォーマンス」の全体監視用 Dashboard 2.0 を作成してください。
各タイルには以下の監視意図を持たせてください:
- スコアカード4枚（全体の健康状態を一目で把握）: クレーム率 / リスクLTV / 離反顧客数 / レビュー件数
- 横棒グラフ（どのオーナーで異常が起きても自動で1位に浮かび上がる監視）: オーナー × シフト帯別 リスクLTV 上位ランキング（車両タイプで色分け）
- 積み上げ棒グラフ（対策前後の時系列変化と課題種別の増減を監視）: 月別（review_month）× 課題カテゴリ別（category、Positive除外）のクレーム件数推移
- グループ棒グラフ（ブランド軸の異常も取りこぼさず検知）: ブランド × シフト帯別 クレーム率
- 明細テーブル（異変を見つけた瞬間に安全な一次データで生の声を確認）: クレーム明細（LTV順・日本語統一＆PIIマスク済みの redacted_review_ja 列と key_issue_ja 列を表示）
- 共通フィルタ（全体監視から任意の現場へ絞り込み）: FRANCHISE_OWNER、SHIFT_BAND

  3. 表示されたら続けてもう1ターン CoCo に指示し、全体監視→異常箇所への即座のドリルダウンを体験する:
    「リスクLTVの横棒グラフをクリックしたら、他のタイル・月別推移・クレーム明細が連動して絞り込まれるように（Chart Actions）設定してください」
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- 4. Cortex Agent × Snowflake Intelligence (CoWork) — 憶測なしで「公式数値 × 一次証言」を深掘りする
-- ============================================================
-- 【ここで「深掘り」とは何をするのか？ なぜ Agent が必要なのか？】
--   1) ダッシュボードで分かるのは「事前に設計した軸の異常（例: 特定オーナーの夜シフトで Wait Time が跳ねている）」まで。
--      現場で具体的な改善策を打つには、「何分待たされ、何がボトルネック（ワンオペ？機器故障？袋詰め？）か」
--      「同じ夜シフトでも好評な EV 側は何が違うのか」「離反した VIP は何に不満を持って帰ったのか」といった
--      事前にグラフ化していない非定型の「なぜ？」を調べる必要がある。
--   2) 素の LLM にそのまま聞くと「夜は混雑するので人手不足が考えられます」といった一般論の憶測（ハルシネーション）を返してしまう。
--      Step 2 の Semantic View（VOICE_SALES_ANALYST）と Step 1 の Cortex Search（REVIEW_SEARCH）を束ねた Agent にすることで、
--        • 数値は必ず Semantic View の公式定義で SQL 集計した実数値を使う（数字のブレ・捏造を防ぐ）
--        • 原因は必ず Cortex Search で引いた実際の口コミ本文（review_id 付き）を根拠にする（勝手な推測を防ぐ）
--      という「裏取りされた深掘り」が自然言語で実行できるようになる。

CREATE OR REPLACE AGENT tb_101.semantic_layer.tokyo_voice_bi_agent
  COMMENT = '4-2 Step4: 公式数値(Semantic View)と一次証言(Cortex Search)を裏取りして深掘りする 東京 顧客の声×売上 BI エージェント'
  PROFILE = '{"display_name": "東京 顧客の声×売上 アナリスト", "color": "blue"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto

  instructions:
    response: "Tasty Bytes 日本事業部の分析アシスタントとして、日本語で簡潔かつ根拠明確に回答してください。データや検索結果に含まれない原因を一般論で推測・捏造せず、必ず確認できた実数値（指標名付き）と実際の口コミ本文（review_id を明記した引用）だけを根拠にしてください。データから確認できない点は『データからは確認できません』と正直に伝えてください。"
    orchestration: "件数・クレーム率・リスクLTV・離反顧客数などの数値集計は必ず VOICE_SALES_ANALYST を使用して公式定義どおりに算出し、現場で起きている具体的な事象・不満や称賛の理由は必ず REVIEW_SEARCH で実際の口コミ本文を検索して裏取りしてください。原因分析・比較・改善提案を求められた場合は、推測で答えずに必ず両方のツールを組み合わせて回答してください。"
    sample_questions:
      - question: "オーナー別・シフト帯別のクレーム率とリスクLTVを比較してください。"
      - question: "Edward Clark の夜シフトと Laura Perez（EVトラック）の夜シフトを比べて、クレーム率・リスクLTV・離反顧客数の差を示し、Edward Clark 側で実際にお客さんが書いている不満を口コミ3件の引用付きで要約したうえで、データに基づく改善案を3つ提案してください。"
      - question: "クレーム後に離反した VIP 顧客は、具体的にどのメニューや現場対応に不満を持って帰っていますか？口コミを引用して整理してください。"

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

-- Snowflake Intelligence / CoWork から全ロールで開けるよう権限付与・登録（setup.sql で MODIFY 権限付与済み）
GRANT USAGE ON AGENT tb_101.semantic_layer.tokyo_voice_bi_agent TO ROLE PUBLIC;

ALTER SNOWFLAKE INTELLIGENCE SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT
  ADD AGENT tb_101.semantic_layer.tokyo_voice_bi_agent;

-- SQL から直接 Agent の自律ツール呼び分け（Analyst + Search 併用）を試す場合（所要目安: 約15〜30秒）
SELECT
    TRY_PARSE_JSON(
        SNOWFLAKE.CORTEX.DATA_AGENT_RUN(
            'TB_101.SEMANTIC_LAYER.TOKYO_VOICE_BI_AGENT',
            $${
                "messages": [
                    {
                        "role": "user",
                        "content": [
                            {
                                "type": "text",
                                "text": "Edward Clark の夜シフトと Laura Perez（EVトラック）の夜シフトを比べて、クレーム率・リスクLTV・離反顧客数の差を示し、Edward Clark 側で実際にお客さんが書いている不満を口コミ3件の引用付きで要約したうえで、来週から着手すべき改善案を3つ提案してください。"
                            }
                        ]
                    }
                ]
            }$$
        )
    ) AS agent_response;


-- ============================================================
-- 5. 継続運用デモ — 4-1 で作ったカスタム AI 関数を新着レビューにそのまま適用する
-- ============================================================
-- 翌月（11月）に新しいレビューが到着しても、4-1 の長いロジックを書き直す必要はない。
-- 日本語統一（AI_TRANSLATE）＋個人情報マスク（AI_REDACT）のあと、
-- 4-1 Step 4 で作成したカスタム AI 関数 enrich_truck_review(...) を1行呼ぶだけで同じ構造化タグが付与される。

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
        -- 4-1 Step 1〜2 と同じ前処理: 英語は日本語化し、連絡先は PII マスクして VARCHAR 文字列化する
        AI_REDACT(IFF(language = 'ja', review, AI_TRANSLATE(review, '', 'ja')))::VARCHAR AS redacted_review_ja
    FROM incoming_november_reviews
),
enriched AS (
    SELECT
        review_id,
        language,
        redacted_review_ja,
        -- 4-1 Step 4 で作成したカスタム AI 関数をそのまま1行で再利用
        tb_101.analytics.enrich_truck_review(redacted_review_ja) AS ai
    FROM cleaned
)
SELECT
    review_id,
    language,
    redacted_review_ja,
    ai:is_complaint::BOOLEAN                      AS is_complaint,
    ai:category::STRING                           AS category,
    ai:sentiment:categories[1]:sentiment::STRING  AS food_sentiment,
    ai:sentiment:categories[2]:sentiment::STRING  AS wait_time_sentiment,
    ai:sentiment:categories[3]:sentiment::STRING  AS service_sentiment,
    ai:mentioned_item::STRING                     AS mentioned_item,
    ai:key_issue_ja::STRING                       AS key_issue_ja
FROM enriched
ORDER BY review_id;

-- まとめ:
-- 新着レビューが到着しても、前処理（AI_TRANSLATE / AI_REDACT）＋カスタム AI 関数 enrich_truck_review で
-- 自動的に AI-Ready 化され、Cortex Search（TARGET_LAG で自動差分更新）と Semantic View を通じて
-- Dashboard 2.0 と Cortex Agent へそのまま反映される。
-- さらに精度評価や低コストモデルへの自動最適化を行いたい場合は、Cortex AI Function Studio
-- （AI_FUNCTION_EVALUATION / AI_FUNCTION_OPTIMIZATION）で関数の呼び出し口を変えずに改善を回せる。
