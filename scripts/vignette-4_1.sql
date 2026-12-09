/***************************************************************************************************
Asset:        Zero to Snowflake - Cortex AI Functions × 構造化データ結合で真因を突き止める (4-1)
Version:      v6
Copyright(c): 2026 Snowflake Inc. All rights reserved.

核メッセージ:
  生の非構造化データ（口コミ）は、言語が混在し個人情報も含まれるため、そのままでは集計も安全な共有もできない。
  まず日本語統一（AI_TRANSLATE）と個人情報マスク（AI_REDACT）で土台を整え、
  目的別 AI 関数（AI_FILTER / AI_CLASSIFY / AI_SENTIMENT / AI_EXTRACT）を少量サンプルで検証したうえで、
  CREATE AI FUNCTION により一連の処理を1つのカスタム AI 関数にまとめて全件適用する。
  最後に構造化データ（注文・トラック・オーナー・顧客 LTV）と JOIN して初めて
  「どのオーナーの・どの時間帯の・いくらのビジネス影響か」が明らかになる。

目次:
  0. セッションの初期設定・対象データの確認（東京 2022年7〜10月 300件）
  1. AI_TRANSLATE                       — 英語レビューの自動言語判定・日本語化を確認
  2. AI_REDACT                          — 日本語統一＋個人情報マスク済みのベーステーブルを作成
  3. 目的別 AI 関数の部品検証（8件）    — AI_FILTER / AI_CLASSIFY / AI_SENTIMENT / AI_EXTRACT を1つずつ確認
  4. CREATE AI FUNCTION（一括適用）     — Step 3 の処理を1つのカスタム AI 関数にまとめて全300件をタグ付け
  5. 【山場】構造化データとの JOIN      — 3ブランドが同一オーナー配下であることを特定・リスク LTV 算出
  6. AI_SIMILARITY                      — 類似レビュー検索と「4-2 Cortex Search」が必要になる2つの壁
  7. AI_AGG ＋ HTML レポート            — 現場改善アクション集約 ＆ CoCo で役員向け HTML レポート生成

前提条件:
  - setup.sql 実行済み
  - ロール tb_data_engineer、ウェアハウス tb_de_wh が利用可能
***************************************************************************************************/

-- ============================================================
-- 0. セッションの初期設定・対象データの確認
-- ============================================================

-- 第4章ハンズオンで使用するロール・データベース・ウェアハウスを設定
USE ROLE tb_data_engineer;
USE DATABASE tb_101;
USE WAREHOUSE tb_de_wh;

-- クエリ履歴から本ハンズオンの実行を識別するためのタグを設定
ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1,"minor":6},"attributes":{"is_quickstart":1,"source":"tastybytes","vignette":"cortex_ai_functions_4_1"}}';

-- 東京エリアの 2022年後半（7〜10月）のレビュー件数と言語内訳を確認（計300件：日本語270件・英語30件）
SELECT
    language,
    COUNT(*)  AS review_count,
    MIN(date) AS min_date,
    MAX(date) AS max_date
FROM tb_101.harmonized.truck_reviews_v
WHERE primary_city = 'Tokyo'
  AND date >= '2022-07-01'
  AND review IS NOT NULL
GROUP BY language
ORDER BY review_count DESC;

-- 実際のレビュー文面を確認（日本語と英語が混在し、クレームや連絡先が自由記述で書かれている）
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
-- まずは英語レビュー5件に対して AI_TRANSLATE を実行し、日本語化の品質を確認する。
-- 第2引数に空文字 '' を指定すると、入力テキストの言語を自動判定して日本語（'ja'）へ翻訳する。

SELECT
    review_id,
    truck_brand_name,
    review                         AS review_raw,
    AI_TRANSLATE(review, '', 'ja') AS review_ja
FROM tb_101.harmonized.truck_reviews_v
WHERE primary_city = 'Tokyo'
  AND date >= '2022-07-01'
  AND language = 'en'
ORDER BY review_id
LIMIT 5;


-- ============================================================
-- 2. AI_REDACT — 個人情報マスクを少数トライし、全300件のクリーンテーブルを確定する
-- ============================================================
-- 自由記述の口コミには、返金希望などの文脈で顧客の氏名・携帯番号・メールアドレスが書かれることがある。
-- 通常の列単位マスキングでは本文列ごと隠すしかなく分析できなくなるが、
-- AI_REDACT を使えばクレームの文脈を残したまま連絡先だけを [NAME] [PHONE_NUMBER] [EMAIL] に伏せられる。

-- [2-a] まずは連絡先が書かれているサンプル5件で AI_REDACT の挙動を少数トライして確認する
--       ※ AI_REDACT の戻り値は VARIANT 型（redact/detect モード両対応のため）なので ::VARCHAR で文字列化する
SELECT
    review_id,
    truck_brand_name,
    review                    AS review_before,
    AI_REDACT(review)::VARCHAR AS review_redacted
FROM tb_101.harmonized.truck_reviews_v
WHERE review_id IN (200003, 200004, 200023, 200024, 200043)
ORDER BY review_id;

-- [2-b] Step 1（AI_TRANSLATE）と [2-a]（AI_REDACT）の品質を確認できたので、
--       全300件を「日本語統一＋PIIマスク済み」に整えたベーステーブルを作成する（所要目安: 約15〜25秒）。
--       実務でも最初にこのクリーン層を確定させることで、以降の全分析・検索・要約に英語や生 PII が混入するのを防ぐ。

CREATE OR REPLACE TABLE tb_101.analytics.tokyo_reviews_clean
    COMMENT = '東京 2022H2 レビュー300件を日本語統一（AI_TRANSLATE）＋個人情報マスク（AI_REDACT）したクリーンテーブル'
AS
WITH translated AS (
    SELECT
        review_id,
        order_id,
        truck_id,
        customer_id,
        date,
        language,
        truck_brand_name,
        review                                                       AS review_raw,
        -- もともと日本語（270件）は翻訳せず原文のまま通し、英語（30件）のみ AI_TRANSLATE で日本語化する
        IFF(language = 'ja', review, AI_TRANSLATE(review, '', 'ja')) AS review_ja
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
    review_raw,
    review_ja,
    -- AI_REDACT の戻り値は VARIANT 型のため、後続の AI 関数や Cortex Search で文字列列として扱えるよう ::VARCHAR を明示
    AI_REDACT(review_ja)::VARCHAR AS redacted_review_ja
FROM translated;

-- 確認①: もともと英語だったレビューもすべて日本語（redacted_review_ja）に統一されている
SELECT
    review_id,
    language,
    truck_brand_name,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE language = 'en'
ORDER BY review_id
LIMIT 5;

-- 確認②: 自由記述に紛れていた氏名・携帯番号・メールだけが伏せ字になり、クレーム内容はそのまま残っている
SELECT
    review_id,
    truck_brand_name,
    review_ja,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE review_ja <> redacted_review_ja
ORDER BY review_id;


-- ============================================================
-- 3. 目的別 AI 関数の部品検証（代表サンプル8件で1つずつ確認）
-- ============================================================
-- 実務ではいきなり全件に複雑な処理を流さず、まず代表的な数件で各 AI 関数の出力を確かめる。
-- ここでは Step 2 で作成した日本語・PIIマスク済みテーブル（tokyo_reviews_clean）から、
-- 待ち時間・設備・接客・価格・料理品質・称賛（元英語やPIIマスク済みを含む）の8件を使って検証する。

-- [3-a] AI_FILTER — キーワード辞書なしで、自然言語の条件からクレーム有無（TRUE / FALSE）を判定する
SELECT
    review_id,
    truck_brand_name,
    AI_FILTER(
        PROMPT('このレビューは料理・待ち時間・接客・設備・価格などに対する不満やクレームを含みますか？ {0}', redacted_review_ja)
    ) AS is_complaint,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE review_id IN (200001, 200003, 200026, 200062, 200091, 200169, 200237, 200276)
ORDER BY review_id;

-- [3-b] AI_CLASSIFY — 決まった6カテゴリ（称賛の受け皿となる 'Positive' を含む）に分類する
SELECT
    review_id,
    truck_brand_name,
    AI_CLASSIFY(
        redacted_review_ja,
        ['Food Quality', 'Wait Time', 'Staff Service', 'Hygiene & Equipment', 'Pricing', 'Positive']
    ):labels[0]::STRING AS category,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE review_id IN (200001, 200003, 200026, 200062, 200091, 200169, 200237, 200276)
ORDER BY review_id;

-- [3-c] AI_SENTIMENT — 「料理の味」と「待ち時間」「接客」の感情を観点別に切り分ける
--       戻り値 JSON の categories[0] は全体評価、[1]〜[3] は指定した観点順の感情になる
WITH sentiment_sample AS (
    SELECT
        review_id,
        truck_brand_name,
        AI_SENTIMENT(
            redacted_review_ja,
            ['Food Quality', 'Wait Time', 'Service']
        ) AS sentiment,
        redacted_review_ja
    FROM tb_101.analytics.tokyo_reviews_clean
    WHERE review_id IN (200001, 200003, 200026, 200062, 200091, 200169, 200237, 200276)
)
SELECT
    review_id,
    truck_brand_name,
    sentiment:categories[0]:sentiment::STRING AS overall_sentiment,
    sentiment:categories[1]:sentiment::STRING AS food_sentiment,
    sentiment:categories[2]:sentiment::STRING AS wait_time_sentiment,
    sentiment:categories[3]:sentiment::STRING AS service_sentiment,
    redacted_review_ja
FROM sentiment_sample
ORDER BY review_id;

-- [3-d] AI_EXTRACT — 質問形式でレビュー本文から言及メニュー名を抜き出す
SELECT
    review_id,
    truck_brand_name,
    AI_EXTRACT(
        text => redacted_review_ja,
        responseFormat => {
            'mentioned_item': 'レビュー内で言及されている具体的なメニュー名を1つ抜き出してください。言及がなければ空文字を返してください。'
        }
    ):response:mentioned_item::STRING AS mentioned_item,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE review_id IN (200001, 200003, 200026, 200062, 200091, 200169, 200237, 200276)
ORDER BY review_id;


-- ============================================================
-- 4. CREATE AI FUNCTION — 1つずつ試した処理を1つのカスタム AI 関数にまとめて全300件に適用
-- ============================================================
-- Step 3 で確認した4つの目的別 AI 関数（AI_FILTER / AI_CLASSIFY / AI_SENTIMENT / AI_EXTRACT）に、
-- 自由生成による「20文字以内の日本語1行要約（AI_COMPLETE）」を加え、
-- CREATE AI FUNCTION で1つの再利用可能なカスタム AI 関数としてパッケージ化する。
--
-- ポイント:
--   • 1回定義すれば、過去300件の一括処理でも 4-2 の新着レビュー処理でも「1行の関数呼び出し」で同じ品質の結果が得られる
--   • Snowflake のスキーマオブジェクトとして RBAC 権限管理や将来の評価・最適化（AI Function Studio）の対象になる

CREATE OR REPLACE AI FUNCTION tb_101.analytics.enrich_truck_review(review_ja VARCHAR)
  RETURNS VARIANT
  COMMENT = '日本語・PIIマスク済みレビュー1件に対し、クレーム判定・カテゴリ・観点別感情・言及メニュー・20字要約を一括で返すカスタム AI 関数'
  AS $$
    OBJECT_CONSTRUCT(
      'is_complaint', AI_FILTER(
        PROMPT('このレビューは料理・待ち時間・接客・設備・価格などに対する不満やクレームを含みますか？ {0}', review_ja)
      ),
      'category', AI_CLASSIFY(
        review_ja,
        ['Food Quality', 'Wait Time', 'Staff Service', 'Hygiene & Equipment', 'Pricing', 'Positive']
      ):labels[0]::STRING,
      'sentiment', AI_SENTIMENT(
        review_ja,
        ['Food Quality', 'Wait Time', 'Service']
      ),
      'mentioned_item', NULLIF(
        AI_EXTRACT(
          text => review_ja,
          responseFormat => {
            'mentioned_item': 'レビュー内で言及されている具体的なメニュー名を1つ抜き出してください。言及がなければ空文字を返してください。'
          }
        ):response:mentioned_item::STRING,
        ''
      ),
      'key_issue_ja', AI_COMPLETE(
        'claude-haiku-4-5',
        '次のフードトラックレビューの要点を日本語20文字以内で1行に要約してください。要点のみを返してください。' || CHR(10) || review_ja
      )::STRING
    )::VARIANT
  $$;

-- 作成したカスタム AI 関数を全300件に1行で適用し、構造化タグ付きテーブルとして保存する（所要目安: 約30〜60秒）
CREATE OR REPLACE TABLE tb_101.analytics.tokyo_reviews_enriched
    COMMENT = 'カスタム AI 関数 enrich_truck_review で全300件に構造化タグを付与したテーブル'
AS
WITH ai_applied AS (
    SELECT
        review_id,
        order_id,
        truck_id,
        customer_id,
        date,
        language,
        truck_brand_name,
        review_raw,
        review_ja,
        redacted_review_ja,
        -- Step 3 で1つずつ試した処理が、この1行のカスタム AI 関数呼び出しで一括実行される
        tb_101.analytics.enrich_truck_review(redacted_review_ja) AS ai
    FROM tb_101.analytics.tokyo_reviews_clean
)
SELECT
    review_id,
    order_id,
    truck_id,
    customer_id,
    date,
    language,
    truck_brand_name,
    review_raw,
    review_ja,
    redacted_review_ja,
    ai:is_complaint::BOOLEAN                      AS is_complaint,
    ai:category::STRING                           AS category,
    ai:sentiment:categories[0]:sentiment::STRING  AS overall_sentiment,
    ai:sentiment:categories[1]:sentiment::STRING  AS food_sentiment,
    ai:sentiment:categories[2]:sentiment::STRING  AS wait_time_sentiment,
    ai:sentiment:categories[3]:sentiment::STRING  AS service_sentiment,
    ai:mentioned_item::STRING                     AS mentioned_item,
    ai:key_issue_ja::STRING                       AS key_issue_ja
FROM ai_applied;

-- 付与された構造化タグを確認（元英語レビューも日本語要約・マスク済み日本語本文で読める）
SELECT
    review_id,
    language,
    truck_brand_name,
    is_complaint,
    category,
    food_sentiment,
    wait_time_sentiment,
    service_sentiment,
    mentioned_item,
    key_issue_ja
FROM tb_101.analytics.tokyo_reviews_enriched
ORDER BY review_id
LIMIT 10;


-- ============================================================
-- 5. 【山場】構造化データとの JOIN — 真因とリスク LTV を突き止める
-- ============================================================

-- [5-a] まず「ブランド × シフト帯別」のクレーム率を集計してみる
SELECT
    r.truck_brand_name,
    COUNT_IF(HOUR(oh.shift_start_time) < 15)                                                                 AS morning_reviews,
    ROUND(COUNT_IF(HOUR(oh.shift_start_time) < 15 AND r.is_complaint) * 100.0
          / NULLIF(COUNT_IF(HOUR(oh.shift_start_time) < 15), 0), 1)                                          AS morning_complaint_pct,
    COUNT_IF(HOUR(oh.shift_start_time) >= 15)                                                                AS evening_reviews,
    ROUND(COUNT_IF(HOUR(oh.shift_start_time) >= 15 AND r.is_complaint) * 100.0
          / NULLIF(COUNT_IF(HOUR(oh.shift_start_time) >= 15), 0), 1)                                         AS evening_complaint_pct
FROM tb_101.analytics.tokyo_reviews_enriched r
JOIN tb_101.raw_pos.order_header oh
  ON r.order_id = oh.order_id
GROUP BY r.truck_brand_name
ORDER BY evening_complaint_pct DESC, evening_reviews DESC;

-- 疑問:
-- The Mac Shack / Kitakata Ramen Bar / The Mega Melt の3ブランドだけ「夕方〜夜」のクレーム率が突出して高い（約80%）。
-- なぜ料理ジャンルが全く異なる3ブランドで、同時に夜だけ問題が起きているのか？
-- ここで、注文・トラック・フランチャイズオーナー・出店場所・東京顧客の累計売上（LTV）を結合して調べる。

-- [5-b] AI タグ付きレビュー × 構造化マスタ / 顧客 LTV の統合テーブルを作成
--       ★ 4-2 の Cortex Search / Semantic View / Cortex Agent すべてがこのテーブルを共通参照する
CREATE OR REPLACE TABLE tb_101.analytics.tokyo_voice_x_sales
    COMMENT = '4-1成果物: 日本語統一・PIIマスク済みレビュー + AIタグ + 構造化マスタ/顧客LTVの統合テーブル（東京2022H2・300件）'
AS
-- 東京エリアでの顧客ごとの累計注文数・累計売上（LTV）・最終注文日時を集計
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
-- 東京顧客の累計 LTV 上位10%（90パーセンタイル）を VIP 基準値として算出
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
    -- franchise_flag = 0 は直営（HQ）、1 はフランチャイズオーナー名を表示
    IFF(t.franchise_flag = 0, 'Corporate (HQ)', f.first_name || ' ' || f.last_name) AS franchise_owner,
    IFF(t.franchise_flag = 0, '直営', 'フランチャイズ')                             AS ownership_type,
    -- EV トラックか非 EV トラックかを日本語ラベル化
    IFF(t.ev_flag = 1, 'EV', '非EV')                                                AS vehicle_type,
    -- シフト開始時刻 15時以降を「夕方〜夜」、それ以前を「朝〜昼」に区分
    IFF(HOUR(oh.shift_start_time) >= 15, '夕方〜夜', '朝〜昼')                      AS shift_band,
    l.location                                                                      AS location_name,
    r.customer_id::VARCHAR                                                          AS customer_id,
    oh.order_total::FLOAT                                                           AS order_total_usd,
    cl.lifetime_ltv_usd::FLOAT                                                      AS lifetime_ltv_usd,
    cl.lifetime_orders,
    -- 累計 LTV が東京顧客の上位10%以上なら VIP と判定
    COALESCE(cl.lifetime_ltv_usd >= lt.vip_ltv_p90, FALSE)                          AS is_vip,
    -- 2022年7〜9月の当該注文が最終注文（10月以降に再来店なし）なら離反フラグを TRUE に設定
    COALESCE(
        oh.order_ts = cl.last_order_ts
        AND cl.last_order_ts >= '2022-07-01'::TIMESTAMP_NTZ
        AND cl.last_order_ts <  '2022-10-01'::TIMESTAMP_NTZ,
        FALSE
    )                                                                               AS is_churned_after_review,
    r.review_raw,
    r.review_ja,
    r.redacted_review_ja,
    r.is_complaint,
    r.category,
    r.overall_sentiment,
    r.food_sentiment,
    r.wait_time_sentiment,
    r.service_sentiment,
    r.mentioned_item,
    r.key_issue_ja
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

-- [5-c]【山場クエリ】オーナー × 車両タイプ × シフト帯別の担当ブランド・クレーム率・リスク LTV・離反顧客数
SELECT
    franchise_id,
    franchise_owner,
    vehicle_type,
    shift_band,
    -- [5-a] で問題が見えた3ブランドが誰の配下にあるかを一覧表示して真因を可視化
    LISTAGG(DISTINCT truck_brand_name, ', ') WITHIN GROUP (ORDER BY truck_brand_name) AS brands,
    COUNT(*)                                                                           AS review_cnt,
    ROUND(COUNT_IF(is_complaint) * 100.0 / COUNT(*), 1)                                AS complaint_rate_pct,
    -- 料理の評価は positive なのに、待ち時間または接客が negative な件数（＝味ではなく運営の問題）
    COUNT_IF(
        is_complaint
        AND food_sentiment = 'positive'
        AND (wait_time_sentiment = 'negative' OR service_sentiment = 'negative')
    )                                                                                  AS food_ok_ops_ng_cnt,
    COUNT_IF(is_complaint AND is_vip)                                                  AS complaint_vip_cnt,
    COUNT_IF(is_complaint AND is_churned_after_review)                                 AS churned_after_complaint_cnt,
    ROUND(SUM(IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0)), 0)                  AS at_risk_ltv_usd
FROM tb_101.analytics.tokyo_voice_x_sales
GROUP BY franchise_id, franchise_owner, vehicle_type, shift_band
ORDER BY at_risk_ltv_usd DESC;

-- 発見:
-- brands 列を見ると、[5-a] でバラバラに見えていた3ブランド（Kitakata Ramen Bar / The Mac Shack / The Mega Melt）は
-- すべて同一フランチャイズオーナー「#181 Edward Clark」が運営する非 EV トラックだったことが一目で判明！
-- ・Edward Clark（非EV）・夕方〜夜: クレーム率・リスク LTV・VIP クレーム・離反顧客数が突出（料理は好評で運営が不満）
-- ・Edward Clark（非EV）・朝〜昼  : クレーム率は低く離反も少ない（昼シフトは問題なし）
-- ・Laura Perez（EV）・夕方〜夜   : 同じ夜間帯でも EV＋複数名体制で安定しており低クレーム

-- [5-d] 対照的な2オーナー（Edward Clark vs Laura Perez）のクレームカテゴリ内訳比較
SELECT
    franchise_owner,
    vehicle_type,
    shift_band,
    category,
    COUNT(*) AS complaint_cnt
FROM tb_101.analytics.tokyo_voice_x_sales
WHERE franchise_owner IN ('Edward Clark', 'Laura Perez')
  AND is_complaint
GROUP BY franchise_owner, vehicle_type, shift_band, category
ORDER BY franchise_owner, shift_band, complaint_cnt DESC;


-- ============================================================
-- 6. AI_SIMILARITY — 類似レビュー検索と「4-2 Cortex Search」への橋渡し
-- ============================================================
-- 日本語・PIIマスク済み本文（redacted_review_ja）に対し、
-- 代表的な不満文「夜の時間帯にワンオペで20分以上待たされ、料理がぬるくなっていた」との意味的な近さを計算する。

SELECT
    review_id,
    truck_brand_name,
    vehicle_type,
    shift_band,
    is_complaint,
    ROUND(AI_SIMILARITY(redacted_review_ja, '夜の時間帯にワンオペで20分以上待たされ、料理がぬるくなっていた'), 3) AS sim_score,
    redacted_review_ja
FROM tb_101.analytics.tokyo_voice_x_sales
ORDER BY sim_score DESC
LIMIT 5;

-- 考察（4-2 で Cortex Search が必要になる2つの壁）:
-- 1) スケールの壁: 300件なら毎回全行計算できるが、数十万件〜数百万件に対して都度フルスキャンするのは非現実的。
-- 2) 評価の向きの壁: 話題（夜・人数・温度）が似ているだけで「夜でも複数スタッフで熱々だった」という称賛レビューが
--    上位に混入する場合がある。検索品質と構造化タグによる絞り込みを両立するには Cortex Search が必要。


-- ============================================================
-- 7. AI_AGG ＋ HTML レポート — 改善アクション集約 ＆ 役員向けブリーフ生成
-- ============================================================
-- 特定した「#181 Edward Clark × 夕方〜夜」のクレーム（PIIマスク済み日本語本文）を AI_AGG で一括集約し、
-- 根本原因3つと来週から現場で実行できる具体的な改善アクションを日本語で提案させる。

SELECT
    COUNT(*) AS target_complaint_count,
    AI_AGG(
        redacted_review_ja,
        'これは東京のあるフードトラック事業者（#181 Edward Clark）の夕方〜夜シフトに寄せられたクレームです。根本原因を3つに整理し、それぞれに対して現場で来週から実行できる具体的な改善アクションを日本語で簡潔に提案してください。'
    ) AS action_plan_ja
FROM tb_101.analytics.tokyo_voice_x_sales
WHERE franchise_id = '181'
  AND shift_band = '夕方〜夜'
  AND is_complaint;

/*--------------------------------------------------------------------------------------------------
 【ハンズオン体験】CoCo in Snowsight で役員向け「緊急改善ブリーフ」HTML レポートを作成する
  意図: 4-1 で突き止めた真因と金額インパクトを、Snowflake のテーブル権限を持たない役員にも
        1枚の静的スナップショットとして即共有し、来週の対策判断へつなげる。

 1. Snowsight 右下の CoCo (Cortex Code) パネルを開く（または Workspaces の + Add New » Report）
 2. 以下のプロンプトをそのまま貼り付けて送信し、1枚の HTML レポートを生成・プレビューする:

tb_data_engineer ロールと tb_de_wh ウェアハウスを使ってください。
TB_101.ANALYTICS.TOKYO_VOICE_X_SALES を分析し、Tasty Bytes 日本事業部の役員が来週の対策を即決できるよう、
「東京フードトラック運営 緊急改善ブリーフ」の HTML レポートを作成してください。

含める内容と意図:
1. エグゼクティブ KPI カード（問題の規模と緊急度を一目で伝える）:
   対象レビュー数、全体クレーム率、Edward Clark 夜シフトのクレーム率、リスクLTV合計、クレーム後離反顧客数
2. 「非構造化だけでは見えなかった真因」の比較チャート（構造化 JOIN で初めて見えた本質を伝える）:
   - ブランド×シフト帯別クレーム率 vs フランチャイズオーナー×シフト帯別リスクLTV（担当ブランド名も明示）の対比
   - 料理の評価（food_sentiment）と運営評価（wait_time_sentiment / service_sentiment）のギャップ（味ではなく現場運営が原因であることの証明）
3. クレーム後に離反した高LTV顧客（VIP）の優先フォローリスト上位5件（即座のリカバリー対象を示す。必ず日本語統一・PIIマスク済みの redacted_review_ja 列を使用）
4. AI_AGG で集約した Edward Clark 夜シフト向けの具体的な改善アクション3点（来週から現場で動く打ち手の合意用）

デザイン: 白背景ベースのクリーンなビジネスレポート調（アクセントカラー #29B5E8）。日本語で作成してください。
--------------------------------------------------------------------------------------------------*/
