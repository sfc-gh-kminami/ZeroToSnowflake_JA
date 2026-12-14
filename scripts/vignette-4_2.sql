/***************************************************************************************************
Asset:        Zero to Snowflake - AI-Ready 統合データを検索・指標・BI・Agent・本番関数に展開する (4-2)
Version:      v5
Copyright(c): 2026 Snowflake Inc. All rights reserved.

ストーリー:
  4-1 で作成した AI-Ready 統合テーブル（TB_101.ANALYTICS.TOKYO_VOICE_X_SALES）を共通土台に、
  ① ハイブリッド検索（Cortex Search）、② 公式指標辞書（Semantic View ＋ Cortex Analyst）、
  ③ 定点モニタリング BI（Dashboard 2.0）、④ 構造化×非構造化を自律横断する Cortex Agent（CoWork）、
  ⑤ 新着レビューも1行で自動タグ付けするカスタム AI 関数（CREATE AI FUNCTION）まで一気通貫で構築する。

目次:
  0. セッションの初期設定
  1. Cortex Search Service      — AI_SIMILARITY の弱点をハイブリッド検索＋AIタグ属性で解消（PII保護付き）
  2. Semantic View & Analyst    — 構造化指標の公式辞書化と「答えられる質問 / 答えられない質問」の確認
  3. Dashboard 2.0 (.dash)      — 【Must②】現場の定点モニタリング BI と Chart Actions 連動
  4. Cortex Agent & CoWork      — Cortex Analyst × Cortex Search を自律連携させるエージェント構築
  5. CREATE AI FUNCTION (GA)    — 4-1 の複合タグ抽出を共通関数化し、継続運用パイプラインへ定着させる

前提条件:
  - setup.sql および scripts/vignette-4_1.sql 実行済み
  - TB_101.ANALYTICS.TOKYO_VOICE_X_SALES（CHANGE_TRACKING = TRUE）が存在すること
  - （推奨）4-1 で作成した TOKYO_VOICE_KPIS / OWNER_SHIFT_SUMMARY / CATEGORY_SUMMARY ビュー

補足:
  - 第4章の指標定義の正（Source of Truth）は本スクリプトの Semantic View（tokyo_voice_sales_sv）。
  - scripts/TASTY_BYTES_BUSINESS_ANALYTICS.yaml は旧 YAML アップロード経路向けの任意/レガシー資産。
***************************************************************************************************/

-- ============================================================
-- 0. セッションの初期設定
-- ============================================================

USE ROLE tb_data_engineer;
USE DATABASE tb_101;
USE WAREHOUSE tb_de_wh;

ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1,"minor":5},"attributes":{"is_quickstart":1,"source":"tastybytes","vignette":"cortex_ai_production_4_2"}}';


-- ============================================================
-- 1. Cortex Search — PIIマスク済み本文 × AIタグ属性フィルタのハイブリッド検索
-- ============================================================
-- 4-1 Step 8 の AI_SIMILARITY で直面した「スケールの壁」と「評価の向きの壁」を解消する。
-- ポイント:
--   • ON 列には AI_REDACT 済みの redacted_review を指定 → 検索結果や Agent 引用から個人情報が漏れない
--   • PRIMARY KEY には VARCHAR 型が必須のため TO_VARCHAR(review_id) AS review_key を指定
--   • ATTRIBUTES に 4-1 で付与した AI タグ（is_complaint, category）と構造化属性を指定

CREATE OR REPLACE CORTEX SEARCH SERVICE tb_101.analytics.tokyo_review_search
  ON redacted_review
  PRIMARY KEY (review_key)
  ATTRIBUTES is_complaint, category, franchise_owner, shift_band, vehicle_type, truck_brand_name, is_vip
  WAREHOUSE = tb_de_wh
  TARGET_LAG = '1 hour'
  EMBEDDING_MODEL = 'snowflake-arctic-embed-l-v2.0'
  COMMENT = '4-2 Step1: 東京レビュー検索（PIIマスク済み本文 + AIタグ/構造化属性フィルタ）'
AS (
  SELECT
      TO_VARCHAR(review_id) AS review_key,
      review_id,
      redacted_review,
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

-- [1-a] 4-1 Step 8（AI_SIMILARITY）と全く同じ検索文をフィルタなしで実行
--       → ベクトル＋キーワード＋再ランキングのハイブリッド検索により、フィルタなしでも
--         EV トラックの称賛レビュー混入が解消され、上位5件すべてが該当クレームになることを確認
SELECT
    value:review_id::INT             AS review_id,
    value:truck_brand_name::STRING   AS truck_brand_name,
    value:franchise_owner::STRING    AS franchise_owner,
    value:shift_band::STRING         AS shift_band,
    value:is_complaint::BOOLEAN      AS is_complaint,
    value:category::STRING           AS category,
    value:redacted_review::STRING    AS review
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "夜の時間帯にワンオペで20分以上待たされ、料理がぬるくなっていた",
                "columns": ["review_id", "truck_brand_name", "franchise_owner", "shift_band", "is_complaint", "category", "redacted_review"],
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
    value:redacted_review::STRING    AS review
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "夜の時間帯の提供スピードとスタッフの対応",
                "columns": ["review_id", "franchise_owner", "vehicle_type", "is_complaint", "category", "redacted_review"],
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
    value:redacted_review::STRING    AS review
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "夜の時間帯の提供スピードとスタッフの対応",
                "columns": ["review_id", "franchise_owner", "vehicle_type", "is_complaint", "category", "redacted_review"],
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
    value:redacted_review::STRING    AS redacted_review
FROM TABLE(FLATTEN(
    PARSE_JSON(
        SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
            'TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH',
            $${
                "query": "返金してほしいので連絡ください",
                "columns": ["review_id", "franchise_owner", "redacted_review"],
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
      COMMENT = '東京 2022H2 の顧客レビュー（AIタグ・PIIマスク済み）と注文・トラック・オーナー・顧客LTVの統合テーブル'
  )
  FACTS (
    rv.order_total            AS order_total_usd COMMENT = '注文金額(USD)',
    rv.customer_ltv           AS lifetime_ltv_usd COMMENT = '顧客の累計購入額(USD)',
    rv.complaint_flag         AS IFF(is_complaint, 1, 0) COMMENT = 'クレーム判定フラグ(1/0)',
    rv.at_risk_ltv            AS IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0) COMMENT = 'クレーム顧客の累計LTV(USD)',
    rv.churned_complaint_flag AS IFF(is_complaint AND is_churned_after_review, 1, 0) COMMENT = 'クレーム後離反フラグ(1/0)',
    rv.food_ok_ops_ng_flag    AS IFF(is_complaint AND food_sentiment = 'positive' AND ops_sentiment = 'negative', 1, 0)
                                 COMMENT = '料理は高評価だが運営が不満のフラグ(1/0)'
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
                        COMMENT = 'AI_COMPLETEが付与した課題カテゴリ（Food Quality / Wait Time / Staff Service / Hygiene & Equipment / Pricing / Positive）',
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

-- Semantic View を SQL から直接クエリして、4-1 の山場クエリと数値が完全一致することを確認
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
    → SEMANTIC_VIEW(...) を使った正確な SQL が生成され、Edward Clark・夕方〜夜（80.0% / $136,704）が返る。

  質問②（非構造化本文の深掘り → あえて答えられないことを確認）:
    「Edward Clark の夜シフトで怒っているお客さんは具体的に何と言っていますか？代表的な口コミを3つ教えて」
    → レビュー本文カラムが Semantic View に存在しないため「答えられない」と明確に返る。
    → 構造化集計は Cortex Analyst、本文検索は Cortex Search、両方を束ねるのが Step 4 の Cortex Agent！
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- 3. Dashboard 2.0 (.dash) — 【Must②】現場の定点モニタリング BI
-- ============================================================
/*--------------------------------------------------------------------------------------------------
 【4-1 HTML レポート と 4-2 Dashboard 2.0 の違い】
  • 4-1 HTML レポート : 1回限りの静的スナップショット配布物（閲覧者に元テーブル権限が不要）
    見本: `scripts/vignette-4_1_tokyo_briefing.html`（集計は 4-1 のサマリー VIEW を想定）
  • 4-2 Dashboard 2.0 : 開くたびにライブ SQL を実行し、閲覧者のロール権限（Caller's Rights＝3章ガバナンス）がそのまま効く定常 BI
    ※計画上は任意キャップストーンでも可だが、本ハンズオンでは Must② として必須体験にする

 【体験方法 A：リポジトリ同梱の完成見本を開く】
  Git 連携済み Workspaces 内の `scripts/tokyo_voice_x_sales.dash` をクリックすると、
  Semantic View を参照する8タイル＋共通フィルタ2種（オーナー / シフト帯）のダッシュボードがそのまま開きます。

 【体験方法 B：CoCo でゼロから生成 ＆ クリック連動（Chart Actions）を追加する】
  1. Workspaces で `+ Add New » Dashboard`（または CoCo チャットで `/dashboard`）を開く
  2. 以下のプロンプトを送信する:

tb_data_engineer ロールと tb_de_wh ウェアハウスを使ってください。
TB_101.SEMANTIC_LAYER.TOKYO_VOICE_SALES_SV（明細表のみ TB_101.ANALYTICS.TOKYO_VOICE_X_SALES）を使って、
「東京 顧客の声 × 売上・運営パフォーマンス」の Dashboard 2.0 を作成してください。
- スコアカード4枚: クレーム率 / リスクLTV / 離反顧客数 / レビュー件数
- 横棒グラフ: オーナー × シフト帯別 リスクLTV（車両タイプで色分け）
- 積み上げ棒グラフ: Edward Clark（非EV）vs Laura Perez（EV）のクレームカテゴリ内訳
- グループ棒グラフ: ブランド × シフト帯別 クレーム率
- 明細テーブル: クレーム明細（LTV順・PIIマスク済みの redacted_review 列と key_issue_ja 列を表示）
- 共通フィルタ: FRANCHISE_OWNER、SHIFT_BAND

  3. 表示されたら続けてもう1ターン CoCo に指示し、対話的な仕上げを体験する:
    「リスクLTVの横棒グラフをクリックしたら、他のタイルとクレーム明細が連動して絞り込まれるように（Chart Actions）設定してください」
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- 4. Cortex Agent × Snowflake Intelligence (CoWork) — 構造化×非構造化の自律連携
-- ============================================================
-- Step 2 の Semantic View（VOICE_SALES_ANALYST）と Step 1 の Cortex Search（REVIEW_SEARCH）を
-- 1つの Cortex Agent に束ね、Snowflake Intelligence / CoWork から自然言語で横断分析できるようにする。

CREATE OR REPLACE AGENT tb_101.semantic_layer.tokyo_voice_bi_agent
  COMMENT = '4-2 Step4: Cortex Analyst(Semantic View) + Cortex Search を束ねた 東京 顧客の声×売上 BI エージェント'
  PROFILE = '{"display_name": "東京 顧客の声×売上 アナリスト", "color": "blue"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto

  instructions:
    response: "Tasty Bytes 日本事業部の分析アシスタントとして、日本語で簡潔かつ根拠明確に回答してください。数値には必ず指標名を添え、口コミを引用するときは review_id を明記してください。"
    orchestration: "件数・クレーム率・リスクLTV・離反顧客数などの数値集計には VOICE_SALES_ANALYST を使用し、顧客が実際に書いた不満や称賛の本文検索には REVIEW_SEARCH を使用してください。比較や原因分析の質問では必ず両方のツールを組み合わせて回答してください。"
    sample_questions:
      - question: "オーナー別・シフト帯別のクレーム率とリスクLTVを比較してください。"
      - question: "Edward Clark の夜シフトと Laura Perez（EVトラック）の夜シフトを比べて、クレーム率・リスクLTV・離反顧客数の差を示し、Edward Clark 側で実際にお客さんが書いている不満を口コミ3件の引用付きで要約したうえで、来週から着手すべき改善案を3つ提案してください。"
      - question: "EVトラックの夜シフトが高く評価されている理由を実際の口コミから教えてください。"

  tools:
    - tool_spec:
        type: "cortex_analyst_text_to_sql"
        name: "VOICE_SALES_ANALYST"
        description: "オーナー・ブランド・車両タイプ(EV/非EV)・シフト帯別のレビュー件数、クレーム率、リスクLTV、クレーム後離反顧客数、売上を正確に集計するツール"
    - tool_spec:
        type: "cortex_search"
        name: "REVIEW_SEARCH"
        description: "PIIマスク済みの顧客レビュー本文を検索するツール。is_complaint, franchise_owner, shift_band, vehicle_type, category, truck_brand_name, is_vip でフィルタ絞り込みが可能"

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
-- 5. 4章の締め：CREATE AI FUNCTION (GA) で日常の本番パイプラインに定着させる
-- ============================================================
-- 「来月以降も毎日届く新着レビューに、毎回 4-1 Step 5 の長い JSON Schema をコピペしますか？」
-- CREATE AI FUNCTION を使えば、プロンプト・モデル・出力スキーマをガバナンス管理された
-- スキーマオブジェクト（カスタム AI 関数）としてパッケージ化し、1行の SQL で呼び出せる。

CREATE OR REPLACE AI FUNCTION tb_101.analytics.analyze_truck_review(review VARCHAR)
  RETURNS VARIANT
  COMMENT = 'レビュー本文から クレーム有無・課題カテゴリ・料理/運営別の感情・要点・言及メニュー を構造化抽出する共通 AI 関数'
  AS $$
    AI_COMPLETE(
      'claude-sonnet-4-6',
      'Analyze this food truck review and return structured JSON only.' || CHR(10) || review,
      response_format => {
        'type': 'json',
        'schema': {
          'type': 'object',
          'properties': {
            'is_complaint':   {'type': 'boolean'},
            'category':       {
              'type': 'string',
              'enum': ['Food Quality', 'Wait Time', 'Staff Service', 'Hygiene & Equipment', 'Pricing', 'Positive']
            },
            'food_sentiment': {'type': 'string', 'enum': ['positive', 'negative', 'neutral']},
            'ops_sentiment':  {'type': 'string', 'enum': ['positive', 'negative', 'neutral']},
            'key_issue_ja':   {'type': 'string'},
            'mentioned_item': {'type': 'string'}
          },
          'required': ['is_complaint', 'category', 'food_sentiment', 'ops_sentiment', 'key_issue_ja', 'mentioned_item']
        }
      }
    )::VARIANT
  $$;

-- 翌月（11月）に届いた想定の新着レビュー3件（日本語クレーム・英語称賛・価格不満）を1行で AI-Ready 化！
WITH incoming_november_reviews(review_id, review) AS (
    SELECT * FROM VALUES
        (300001, '11月の夜8時ごろ、Tonkotsu Ramenを購入。相変わらずスープは濃厚で美味しいけど、またスタッフ一人で回していて15分待ち。前よりはマシだけど夜はやっぱり不安。'),
        (300002, 'Lunch rush at the Muji stop and the Combo Fried Rice was ready in three minutes. Smoky, light, and the electric truck was so quiet. Great value.'),
        (300003, 'Lobster Mac & Cheese が$18はさすがに高い。量も少なめで、ロブスターの身もほんの少し。味は悪くないけどリピートはないかな。')
)
SELECT
    review_id,
    review,
    tb_101.analytics.analyze_truck_review(review)               AS ai_tags,
    ai_tags:is_complaint::BOOLEAN                               AS is_complaint,
    ai_tags:category::STRING                                    AS category,
    ai_tags:food_sentiment::STRING                              AS food_sentiment,
    ai_tags:ops_sentiment::STRING                               AS ops_sentiment,
    ai_tags:mentioned_item::STRING                              AS mentioned_item
FROM incoming_november_reviews
ORDER BY review_id;

-- まとめ:
-- 新着レビューが到着しても analyze_truck_review(review) と AI_REDACT(review) で自動的に AI-Ready 化され、
-- Cortex Search（TARGET_LAG で自動差分更新）と Semantic View を通じて Dashboard 2.0 と Cortex Agent にそのまま反映される。
-- さらに精度評価や低コストモデルへの自動最適化を行いたい場合は、GA 済みの Cortex AI Function Studio
-- （AI_FUNCTION_EVALUATION / AI_FUNCTION_OPTIMIZATION）で関数インターフェースを変えずに改善を回せる。

-- ============================================================
-- クリーンアップ
-- ============================================================
-- 第4章（4-1 / 4-2）で作成した Snowflake オブジェクトをまとめて削除する場合は
-- scripts/vignette-4_cleanup.sql を実行してください（setup / Vignette 1〜3 の共有オブジェクトは残します）。
