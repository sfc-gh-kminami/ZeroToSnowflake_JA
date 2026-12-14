/***************************************************************************************************
Asset:        Zero to Snowflake - Cortex AI Functions × 構造化データ結合で真因を突き止める (4-1)
Version:      v5
Copyright(c): 2026 Snowflake Inc. All rights reserved.

核メッセージ:
  生の非構造化データ（口コミ）は、そのままでは集計も安全な共有もできない。
  AI 関数で段階的にタグ付け・PII マスクして「AI-Ready」に整え、構造化データ（注文・トラック・
  オーナー・顧客 LTV）と JOIN して初めて「誰の・どこの・いくらの問題か」が明らかになる。

目次:
  0. セッションの初期設定・対象データの確認（東京 2022年7〜10月 300件）
  1. AI_TRANSLATE              — 英語レビューを自動言語判定で日本語化
  2. AI_FILTER                 — 自然言語条件でクレーム行を抽出（ブランド×シフト集計）
  3. AI_CLASSIFY / AI_SENTIMENT — 課題カテゴリ分類と「料理 vs 待ち時間 vs 接客」観点別感情
  4. AI_EXTRACT                — 質問形式でのメニュー名・不満点・再訪意向の抽出
  5. AI_COMPLETE (JSON Schema) — 複合タグを一括付与してテーブル化（300件）
  6. 【山場】構造化データとの JOIN — AI-Ready 統合テーブル作成 ＆ 真因・リスク LTV の特定
  6b. 可視化用サマリー VIEW     — HTML レポート / Dashboard 2.0 が参照する KPI・内訳ビュー
  7. 伏線回収① AI_REDACT       — 自由記述内の個人情報（氏名・電話・メール）マスク確認
  8. 伏線回収② AI_SIMILARITY   — ベクトル類似度検索と「4-2 Cortex Search」への橋渡し
  9. AI_AGG ＋ Must①           — 現場改善アクション集約 ＆ 役員向け HTML レポート出力

前提条件:
  - setup.sql 実行済み
  - ロール tb_data_engineer、ウェアハウス tb_de_wh が利用可能
***************************************************************************************************/

-- ============================================================
-- 0. セッションの初期設定・対象データの確認
-- ============================================================

USE ROLE tb_data_engineer;
USE DATABASE tb_101;
USE WAREHOUSE tb_de_wh;

ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1,"minor":5},"attributes":{"is_quickstart":1,"source":"tastybytes","vignette":"cortex_ai_functions_4_1"}}';

-- 東京エリアの 2022年後半（7〜10月）のレビュー件数と言語内訳を確認（計300件：日本語270件・英語30件）
SELECT
    language,
    COUNT(*)        AS review_count,
    MIN(date)       AS min_date,
    MAX(date)       AS max_date
FROM tb_101.harmonized.truck_reviews_v
WHERE primary_city = 'Tokyo'
  AND date >= '2022-07-01'
  AND review IS NOT NULL
GROUP BY language
ORDER BY review_count DESC;

-- 実際のレビュー文面をサンプル確認（日本語・英語が混在し、注文メニューや待ち時間の不満が書かれている）
SELECT
    review_id,
    date,
    language,
    truck_brand_name,
    review
FROM tb_101.harmonized.truck_reviews_v
WHERE primary_city = 'Tokyo'
  AND date >= '2022-07-01'
  AND review IS NOT NULL
ORDER BY review_id
LIMIT 10;


-- ============================================================
-- 1. AI_TRANSLATE — 英語レビューを自動言語判定で日本語化する
-- ============================================================
-- ソース言語に空文字 '' を指定すると自動判定される。
-- ポイント: 人間が読む用途には翻訳列が便利だが、固有名詞（例: 出店場所の "Coca-Cola stop"）が
-- 意訳される場合があるため、後続のメニュー名抽出などの AI 処理には原文 review 列を残して使う。

SELECT
    review_id,
    truck_brand_name,
    review,
    AI_TRANSLATE(review, '', 'ja') AS review_ja
FROM tb_101.harmonized.truck_reviews_v
WHERE primary_city = 'Tokyo'
  AND date >= '2022-07-01'
  AND language = 'en'
ORDER BY review_id
LIMIT 6;


-- ============================================================
-- 2. AI_FILTER — 自然言語の条件でクレームだけを抽出する
-- ============================================================
-- キーワード辞書を作らなくても、自然言語の問いかけで TRUE / FALSE 判定ができる。
-- 注文ヘッダ（order_header）のシフト開始時刻と合わせて、ブランド×シフト帯別の発生率を見る。

WITH filtered AS (
    SELECT
        r.review_id,
        r.truck_brand_name,
        IFF(HOUR(oh.shift_start_time) >= 15, '夕方〜夜', '朝〜昼') AS shift_band,
        r.review,
        AI_FILTER(
            PROMPT('Does this review express operational issues, long wait times, or service complaints? {0}', r.review)
        ) AS is_ops_complaint
    FROM tb_101.harmonized.truck_reviews_v r
    JOIN tb_101.raw_pos.order_header oh
      ON r.order_id = oh.order_id
    WHERE r.primary_city = 'Tokyo'
      AND r.date >= '2022-07-01'
      AND r.review IS NOT NULL
)
SELECT
    truck_brand_name,
    COUNT_IF(shift_band = '朝〜昼')                                                        AS morning_reviews,
    ROUND(COUNT_IF(shift_band = '朝〜昼' AND is_ops_complaint) * 100.0
          / NULLIF(COUNT_IF(shift_band = '朝〜昼'), 0), 1)                                 AS morning_complaint_pct,
    COUNT_IF(shift_band = '夕方〜夜')                                                      AS evening_reviews,
    ROUND(COUNT_IF(shift_band = '夕方〜夜' AND is_ops_complaint) * 100.0
          / NULLIF(COUNT_IF(shift_band = '夕方〜夜'), 0), 1)                               AS evening_complaint_pct
FROM filtered
GROUP BY truck_brand_name
ORDER BY evening_complaint_pct DESC, evening_reviews DESC;

-- 考察:
-- The Mac Shack / Kitakata Ramen Bar / The Mega Melt の3ブランドだけ「夕方〜夜」のクレーム率が約80%と突出。
-- なぜ料理ジャンルが全く異なる3ブランドで、同時に夜だけ問題が起きているのか？レビュー本文だけではまだ分からない。


-- ============================================================
-- 3. AI_CLASSIFY / AI_SENTIMENT — 課題分類と観点別の感情分析
-- ============================================================
-- 「味が落ちたのか、それとも運営（待ち時間・接客）の問題なのか」を観点別に切り分ける。
-- あえて AI_CLASSIFY の候補ラベルに 'Positive'（称賛の逃げ道）を入れずに実行し、挙動を確認する。

WITH classified AS (
    SELECT
        r.review_id,
        r.truck_brand_name,
        IFF(HOUR(oh.shift_start_time) >= 15, '夕方〜夜', '朝〜昼') AS shift_band,
        AI_CLASSIFY(
            r.review,
            ['Food Quality', 'Wait Time', 'Staff Service', 'Hygiene & Equipment', 'Pricing']
        ):labels[0]::STRING AS raw_category,
        AI_SENTIMENT(
            r.review,
            ['Food Quality', 'Wait Time', 'Service']
        ) AS aspect_sentiment,
        r.review
    FROM tb_101.harmonized.truck_reviews_v r
    JOIN tb_101.raw_pos.order_header oh
      ON r.order_id = oh.order_id
    WHERE r.primary_city = 'Tokyo'
      AND r.date >= '2022-07-01'
      AND r.truck_brand_name IN ('The Mac Shack', 'Kitakata Ramen Bar', 'The Mega Melt')
)
SELECT
    review_id,
    truck_brand_name,
    shift_band,
    raw_category,
    aspect_sentiment:categories[0]:sentiment::STRING AS overall_sentiment,
    aspect_sentiment:categories[1]:sentiment::STRING AS food_quality_sentiment,
    aspect_sentiment:categories[2]:sentiment::STRING AS wait_time_sentiment,
    aspect_sentiment:categories[3]:sentiment::STRING AS service_sentiment,
    review
FROM classified
ORDER BY review_id
LIMIT 15;

-- 考察:
-- 1) 夜のクレームでも food_quality_sentiment は positive が多い一方、wait_time / service が negative に偏る
--    → レシピや味の問題ではなく「夜シフトの現場オペレーション」が原因。
-- 2) AI_CLASSIFY の候補に 'Positive' が無いと、褒めているレビューまで 'Food Quality' 等に押し込まれる
--    → Step 5 の本番テーブル化では 'Positive' を含めた網羅的な enum を定義する。


-- ============================================================
-- 4. AI_EXTRACT — 自由記述から質問形式でエンティティを抜き出す
-- ============================================================
-- スキーマ定義なしで「言及メニュー」「具体的な不満」「再来店意向」を手軽に抽出する。

SELECT
    review_id,
    truck_brand_name,
    AI_EXTRACT(
        text => review,
        responseFormat => {
            'mentioned_item': 'What specific menu item is mentioned? Return null if none.',
            'pain_point':     'What specific operational issue or complaint is described?',
            'revisit_intent': 'Will the customer visit again? (yes / no / uncertain)'
        }
    ):response AS extracted,
    review
FROM tb_101.harmonized.truck_reviews_v
WHERE review_id IN (200001, 200006, 200011, 200026, 200049, 200091, 200143, 200169, 200237, 200276)
ORDER BY review_id;


-- ============================================================
-- 5. AI_COMPLETE (JSON Schema) — 複合タグを一括付与してテーブル化する
-- ============================================================
-- 300件のレビューに対し、型と選択肢（enum、'Positive' 含む）を厳密に固定した JSON Schema で
-- 6項目を一括推論し、後続ステップで繰り返し使えるテーブルとして保存する（所要目安: 約15〜25秒）。

CREATE OR REPLACE TABLE tb_101.analytics.tokyo_reviews_enriched AS
WITH raw_ai AS (
    SELECT
        review_id,
        order_id,
        truck_id,
        customer_id,
        date,
        language,
        truck_brand_name,
        review,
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
        )::VARIANT AS ai
    FROM tb_101.harmonized.truck_reviews_v
    WHERE primary_city = 'Tokyo'
      AND date >= '2022-07-01'
      AND review IS NOT NULL
)
SELECT
    review_id,
    order_id,
    truck_id,
    customer_id,
    date,
    language,
    truck_brand_name,
    review,
    ai:is_complaint::BOOLEAN                         AS is_complaint,
    ai:category::STRING                              AS category,
    ai:food_sentiment::STRING                        AS food_sentiment,
    ai:ops_sentiment::STRING                         AS ops_sentiment,
    NULLIF(ai:key_issue_ja::STRING, 'null')          AS key_issue_ja,
    NULLIF(ai:mentioned_item::STRING, 'null')        AS mentioned_item
FROM raw_ai;

-- 付与された構造化タグの確認
SELECT
    review_id,
    truck_brand_name,
    is_complaint,
    category,
    food_sentiment,
    ops_sentiment,
    key_issue_ja,
    mentioned_item
FROM tb_101.analytics.tokyo_reviews_enriched
ORDER BY review_id
LIMIT 10;


-- ============================================================
-- 6. 【山場】構造化データとの JOIN — AI-Ready 統合テーブルの完成
-- ============================================================
-- AI が付与したタグ（tokyo_reviews_enriched）に、自由記述の PII マスク（AI_REDACT）を加え、
-- 注文（order_header）・トラック（truck）・フランチャイズ（franchise）・出店場所（location）・
-- 東京顧客の累計売上（LTV）・VIP判定・クレーム後離反フラグを結合した実体テーブルを作成する。
--
-- ★ 4-2 の Cortex Search / Semantic View / Dashboard 2.0 / Cortex Agent すべてがこのテーブルを共通参照する。

CREATE OR REPLACE TABLE tb_101.analytics.tokyo_voice_x_sales
    COMMENT = '4-1成果物: AIタグ + PIIマスク済み本文 + 構造化マスタ/顧客LTVの統合テーブル（東京2022H2・300件）'
AS
WITH cust_last AS (
    SELECT
        oh.customer_id,
        MAX(oh.order_ts)    AS last_order_ts,
        COUNT(*)            AS lifetime_orders,
        SUM(oh.order_total) AS lifetime_ltv_usd
    FROM tb_101.raw_pos.order_header oh
    JOIN tb_101.raw_pos.truck t
      ON oh.truck_id = t.truck_id
    WHERE oh.customer_id IS NOT NULL
      AND t.primary_city = 'Tokyo'
    GROUP BY oh.customer_id
),
ltv_thresh AS (
    SELECT
        PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY lifetime_ltv_usd) AS vip_ltv_p90
    FROM cust_last
)
SELECT
    r.review_id,
    r.order_id::VARCHAR                                                             AS order_id,
    r.date                                                                          AS review_date,
    r.language,
    r.truck_id,
    r.truck_brand_name,
    t.franchise_id::VARCHAR                                                         AS franchise_id,
    IFF(t.franchise_flag = 0, 'Corporate (HQ)', f.first_name || ' ' || f.last_name) AS franchise_owner,
    IFF(t.franchise_flag = 0, '直営', 'フランチャイズ')                             AS ownership_type,
    IFF(t.ev_flag = 1, 'EV', '非EV')                                                AS vehicle_type,
    IFF(HOUR(oh.shift_start_time) >= 15, '夕方〜夜', '朝〜昼')                      AS shift_band,
    l.location                                                                      AS location_name,
    r.customer_id::VARCHAR                                                          AS customer_id,
    oh.order_total::FLOAT                                                           AS order_total_usd,
    cl.lifetime_ltv_usd::FLOAT                                                      AS lifetime_ltv_usd,
    cl.lifetime_orders,
    COALESCE(cl.lifetime_ltv_usd >= lt.vip_ltv_p90, FALSE)                          AS is_vip,
    COALESCE(
        oh.order_ts = cl.last_order_ts
        AND cl.last_order_ts >= '2022-07-01'::TIMESTAMP_NTZ
        AND cl.last_order_ts <  '2022-10-01'::TIMESTAMP_NTZ,
        FALSE
    )                                                                               AS is_churned_after_review,
    r.review,
    -- メール・携帯番号パターンを含む行のみ AI_REDACT で氏名・連絡先をマスク（約3秒で完了）
    IFF(
        REGEXP_LIKE(r.review, '.*(@|0[789]0-[0-9]{4}-[0-9]{4}).*'),
        AI_REDACT(r.review),
        r.review
    )                                                                               AS redacted_review,
    r.is_complaint,
    r.category,
    r.food_sentiment,
    r.ops_sentiment,
    r.key_issue_ja,
    r.mentioned_item
FROM tb_101.analytics.tokyo_reviews_enriched r
JOIN tb_101.raw_pos.order_header oh
  ON r.order_id = oh.order_id
JOIN tb_101.raw_pos.truck t
  ON r.truck_id = t.truck_id
LEFT JOIN tb_101.raw_pos.franchise f
  ON t.franchise_id = f.franchise_id
LEFT JOIN tb_101.raw_pos.location l
  ON oh.location_id = l.location_id
LEFT JOIN cust_last cl
  ON r.customer_id = cl.customer_id
CROSS JOIN ltv_thresh lt;

-- 4-2 の Cortex Search 自動差分更新（INCREMENTAL）用に CHANGE_TRACKING を有効化
ALTER TABLE tb_101.analytics.tokyo_voice_x_sales SET CHANGE_TRACKING = TRUE;

-- ビュー名参照との互換用エイリアスビュー
CREATE OR REPLACE VIEW tb_101.analytics.tokyo_voice_x_sales_v AS
SELECT * FROM tb_101.analytics.tokyo_voice_x_sales;


-- ============================================================
-- 6b. 可視化用サマリー VIEW — HTML レポート / Dashboard 向けの薄い集計レイヤ
-- ============================================================
-- Must① の HTML レポートと 4-2 の Dashboard 2.0 が同じ定義の KPI / 内訳を参照できるようにする。
-- 明細は tokyo_voice_x_sales、集計は以下 3 ビューに分離する（再計算コストを抑え、プロンプトも簡潔になる）。

CREATE OR REPLACE VIEW tb_101.analytics.tokyo_voice_kpis
  COMMENT = '4-1: 東京 Voice×Sales 全体 KPI（HTML レポートのスコアカード用）'
AS
SELECT
    COUNT(*)                                                        AS total_reviews,
    COUNT_IF(is_complaint)                                          AS complaint_count,
    ROUND(COUNT_IF(is_complaint) * 100.0 / NULLIF(COUNT(*), 0), 1)  AS complaint_rate_pct,
    COUNT_IF(is_complaint AND franchise_id = '181' AND shift_band = '夕方〜夜')
                                                                    AS edward_night_complaint_count,
    ROUND(
        COUNT_IF(is_complaint AND franchise_id = '181' AND shift_band = '夕方〜夜') * 100.0
        / NULLIF(COUNT_IF(franchise_id = '181' AND shift_band = '夕方〜夜'), 0),
        1
    )                                                               AS edward_night_complaint_rate_pct,
    ROUND(SUM(IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0)), 0) AS at_risk_ltv_usd,
    COUNT_IF(is_complaint AND is_churned_after_review)               AS churned_after_complaint_count,
    COUNT_IF(is_complaint AND is_vip)                               AS complaint_vip_count
FROM tb_101.analytics.tokyo_voice_x_sales;

CREATE OR REPLACE VIEW tb_101.analytics.tokyo_voice_owner_shift_summary
  COMMENT = '4-1: オーナー × 車両タイプ × シフト帯別サマリー（真因比較チャート用）'
AS
SELECT
    franchise_id,
    franchise_owner,
    vehicle_type,
    shift_band,
    COUNT(*)                                                                            AS review_cnt,
    ROUND(COUNT_IF(is_complaint) * 100.0 / NULLIF(COUNT(*), 0), 1)                      AS complaint_rate_pct,
    COUNT_IF(is_complaint AND food_sentiment = 'positive' AND ops_sentiment = 'negative') AS food_ok_ops_ng_cnt,
    COUNT_IF(is_complaint AND is_vip)                                                   AS complaint_vip_cnt,
    COUNT_IF(is_complaint AND is_churned_after_review)                                  AS churned_after_complaint_cnt,
    ROUND(SUM(IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0)), 0)                   AS at_risk_ltv_usd
FROM tb_101.analytics.tokyo_voice_x_sales
GROUP BY ALL;

CREATE OR REPLACE VIEW tb_101.analytics.tokyo_voice_category_summary
  COMMENT = '4-1: オーナー × シフト帯 × カテゴリ別クレーム件数（カテゴリ内訳チャート用）'
AS
SELECT
    franchise_owner,
    shift_band,
    category,
    COUNT(*) AS complaint_cnt
FROM tb_101.analytics.tokyo_voice_x_sales
WHERE is_complaint
GROUP BY ALL;

-- 【山場クエリ】オーナー × 車両タイプ × シフト帯別のクレーム率・リスク LTV・離反顧客数
-- （6b の tokyo_voice_owner_shift_summary と同じ定義。学習のため明示 SELECT も残す）
SELECT
    franchise_id,
    franchise_owner,
    vehicle_type,
    shift_band,
    review_cnt,
    complaint_rate_pct,
    food_ok_ops_ng_cnt,
    complaint_vip_cnt,
    churned_after_complaint_cnt,
    at_risk_ltv_usd
FROM tb_101.analytics.tokyo_voice_owner_shift_summary
ORDER BY at_risk_ltv_usd DESC;

-- 発見:
-- Step 2 でバラバラに見えていた3ブランド（The Mac Shack / Kitakata Ramen Bar / The Mega Melt）は、
-- すべて同一フランチャイズオーナー「#181 Edward Clark」が運営する非EVトラックだったことが判明！
-- ・Edward Clark（非EV）・夕方〜夜: クレーム率 80.0%、リスクLTV $136,704（2位の約15倍）、VIP 28名、離反 24名
-- ・Edward Clark（非EV）・朝〜昼  : クレーム率 13.3%、離反 0名（昼シフトは問題なし）
-- ・Laura Perez（EV 3台）・夕方〜夜: クレーム率 11.1%、リスクLTV $9,133、離反 0名（夜でもEV＋複数名体制は安定）

-- 2オーナー（Edward Clark vs Laura Perez）のクレームカテゴリ内訳比較
SELECT
    franchise_owner,
    shift_band,
    category,
    complaint_cnt
FROM tb_101.analytics.tokyo_voice_category_summary
WHERE franchise_owner IN ('Edward Clark', 'Laura Perez')
ORDER BY franchise_owner, shift_band, complaint_cnt DESC;


-- ============================================================
-- 7. 伏線回収① AI_REDACT — 自由記述に紛れた個人情報のマスク確認
-- ============================================================
-- 3章（Horizon ガバナンス）の列単位マスキングポリシーでは、自由記述テキストの途中に書かれた
-- 氏名・携帯番号・メールアドレスまでは隠せない。
-- AI_REDACT により、文脈（ぬるい・返金希望など）を残したまま連絡先だけが [NAME] [PHONE_NUMBER] [EMAIL] に伏せられる。

SELECT
    review_id,
    franchise_owner,
    shift_band,
    review,
    redacted_review
FROM tb_101.analytics.tokyo_voice_x_sales
WHERE review <> redacted_review
ORDER BY review_id;


-- ============================================================
-- 8. 伏線回収② AI_SIMILARITY — 類似クレーム検索と「4-2 Cortex Search」への橋渡し
-- ============================================================
-- 代表的な不満文「夜の時間帯にワンオペで20分以上待たされ、料理がぬるくなっていた」との意味的な近さを計算する。

SELECT
    review_id,
    truck_brand_name,
    vehicle_type,
    shift_band,
    is_complaint,
    ROUND(AI_SIMILARITY(review, '夜の時間帯にワンオペで20分以上待たされ、料理がぬるくなっていた'), 3) AS sim_score,
    redacted_review
FROM tb_101.analytics.tokyo_voice_x_sales
ORDER BY sim_score DESC
LIMIT 5;

-- 考察（4-2 Cortex Search が必要になる2つの壁）:
-- 1) スケールの壁: 300件ならその場で計算できるが、12万件〜数百万件に対して毎回全行比較するのは非現実的。
-- 2) 評価の向きの壁: 上位5件の中に「21時過ぎでも複数スタッフで熱々だった」という EV トラックの称賛レビューが混入する。
--    話題（夜・人数・温度）が近いだけで評価が逆の文を除外するには、ハイブリッド検索＋AIタグ属性フィルタを持つ Cortex Search が必要。


-- ============================================================
-- 9. AI_AGG ＋ Must① — 改善アクション集約 ＆ 役員向け HTML レポート生成
-- ============================================================
-- 特定した「#181 Edward Clark × 夕方〜夜」のクレーム48件を AI_AGG で1回で要約し、来週からの改善案に落とし込む。

SELECT
    COUNT(*) AS target_complaint_count,
    AI_AGG(
        redacted_review,
        'これは東京のあるフードトラック事業者（#181 Edward Clark）の夕方〜夜シフトに寄せられたクレームです。根本原因を3つに整理し、それぞれに対して現場で来週から実行できる具体的な改善アクションを日本語で簡潔に提案してください。'
    ) AS action_plan_ja
FROM tb_101.analytics.tokyo_voice_x_sales
WHERE franchise_id = '181'
  AND shift_band = '夕方〜夜'
  AND is_complaint;

/*--------------------------------------------------------------------------------------------------
 【Must① ハンズオン体験】役員向け「緊急改善ブリーフ」HTML レポート

 HTML レポートは AI 分析結果の「共有」レイヤです（閲覧者に元テーブル権限がなくても、
 埋め込まれたスナップショットを読めます）。4-2 の Dashboard 2.0（.dash）はライブ権限付き BI です。

 【体験方法 A：リポジトリ同梱の完成見本を開く】
  Git 連携済み Workspaces で `scripts/vignette-4_1_tokyo_briefing.html` を開き、
  KPI / チャート / VIP フォローリストの構成を確認する（数値はハンズオン想定の見本）。

 【体験方法 B：CoCo でライブデータから生成する】
  1. Snowsight 右下の CoCo パネルを開く（または Workspaces の + Add New » Report）
  2. 以下のプロンプトをそのまま貼り付けて送信し、1枚の HTML レポートを生成・プレビューする:

tb_data_engineer ロールと tb_de_wh ウェアハウスを使ってください。
次のビューを主に使い、必要なら TB_101.ANALYTICS.TOKYO_VOICE_X_SALES の明細も参照して、
Tasty Bytes 日本事業部の役員向け「東京フードトラック運営 緊急改善ブリーフ」HTML レポートを作成してください。
- TB_101.ANALYTICS.TOKYO_VOICE_KPIS
- TB_101.ANALYTICS.TOKYO_VOICE_OWNER_SHIFT_SUMMARY
- TB_101.ANALYTICS.TOKYO_VOICE_CATEGORY_SUMMARY

含める内容:
1. エグゼクティブ KPI カード（対象レビュー数、全体クレーム率、Edward Clark 夜シフトのクレーム率、リスクLTV合計、クレーム後離反顧客数）
2. 「非構造化だけでは見えなかった真因」の比較チャート:
   - オーナー×シフト帯別リスクLTV（tokyo_voice_owner_shift_summary）
   - Edward Clark vs Laura Perez のクレームカテゴリ内訳（tokyo_voice_category_summary）
3. クレーム後に離反した高LTV顧客（VIP）の優先フォローリスト上位5件（必ず PII マスク済みの redacted_review 列を使用）
4. 直前の AI_AGG 結果を踏まえた Edward Clark 夜シフト向けの具体的な改善アクション3点

デザイン: 白背景ベースのクリーンなビジネスレポート調（アクセントカラー #29B5E8）。日本語で作成してください。

 完了したら scripts/vignette-4_2.sql に進み、同じ AI-Ready テーブルを Cortex Search /
 Semantic View / Dashboard 2.0 / Cortex Agent へ展開します。
--------------------------------------------------------------------------------------------------*/
