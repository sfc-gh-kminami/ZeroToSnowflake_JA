/***************************************************************************************************
Asset:        Zero to Snowflake - Cortex AI Functions × 構造化データ結合で真因を突き止める (4-1)
Version:      v7
Copyright(c): 2026 Snowflake Inc. All rights reserved.

核メッセージ:
  生の非構造化データ（口コミ）は、言語が混在し個人情報も含まれるため、そのままでは集計も安全な共有もできない。
  非構造化データにもメダリオンアーキテクチャの考え方を適用し、5つの AI 関数で段階的に価値を高める:
    • Bronze (生データ)  : 日英混在・個人情報入りの口コミ（truck_reviews_v）
    • Silver (Clean)     : AI_TRANSLATE（日本語統一）＋ AI_REDACT（個人情報マスク）
    • Silver+ (Enrich)   : AI_FILTER（クレーム判定）＋ AI_CLASSIFY（話題5カテゴリ分類）を1クエリで同時付与
    • Gold (構造化 JOIN) : 注文・トラック・オーナー・顧客 LTV と結合して真因と金額インパクトを特定
    • 活用               : AI_AGG で改善アクションを集約 ＋ CoCo で役員向け HTML レポート生成

目次:
  0. Bronze — セッションの初期設定・対象データの確認（東京 2022年7〜10月 300件）
  1. Silver — AI_TRANSLATE ＋ AI_REDACT で日本語統一・PIIマスク済みテーブルを作成
  2. Silver+ — AI_FILTER ＋ AI_CLASSIFY を1クエリで実行し、クレーム判定と話題5カテゴリを付与
  3. 【山場】Gold — 構造化データとの JOIN で真因（オーナー・時間帯）とリスク LTV を特定
  4. 活用 — AI_AGG で現場改善アクション集約 ＆ CoCo で役員向け HTML レポート生成
  Appendix. CREATE AI FUNCTION — AI_FILTER ＋ AI_CLASSIFY を1つのカスタム AI 関数として登録

前提条件:
  - setup.sql 実行済み（tb_101.harmonized.truck_reviews_v / tokyo_customer_ltv_v が存在すること）
  - ロール tb_data_engineer、ウェアハウス tb_de_wh が利用可能
***************************************************************************************************/

-- ============================================================
-- 0. Bronze — セッションの初期設定・対象データの確認
-- ============================================================

-- 第4章ハンズオンで使用するロール・データベース・ウェアハウスを設定
USE ROLE tb_data_engineer;
USE DATABASE tb_101;
USE WAREHOUSE tb_de_wh;

-- クエリ履歴から本ハンズオンの実行を識別するためのタグを設定
ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1,"minor":7},"attributes":{"is_quickstart":1,"source":"tastybytes","vignette":"cortex_ai_functions_4_1"}}';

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
-- 1. Silver（Clean）— AI_TRANSLATE ＋ AI_REDACT で土台を整える
-- ============================================================
-- いきなり全件を加工せず、まず少量サンプルで翻訳と個人情報マスクの品質を確認してから全300件に適用する。

-- [1-a] AI_TRANSLATE: 英語レビュー5件を自動言語判定（第2引数 ''）で日本語化する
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

-- [1-b] AI_REDACT: 連絡先が書かれているサンプル5件で個人情報マスクの挙動を確認する
--       通常の列マスキングでは本文列ごと隠すしかないが、AI_REDACT なら文脈を残したまま
--       氏名・携帯番号・メールだけを [NAME] [PHONE_NUMBER] [EMAIL] に伏せられる。
--       ※ AI_REDACT の戻り値は VARIANT 型のため ::VARCHAR で文字列化する
SELECT
    review_id,
    truck_brand_name,
    review                     AS review_before,
    AI_REDACT(review)::VARCHAR AS review_redacted
FROM tb_101.harmonized.truck_reviews_v
WHERE review_id IN (200003, 200004, 200023, 200024, 200043)
ORDER BY review_id;

-- [1-c] 全300件を「日本語統一＋PIIマスク済み」にした Silver（Clean）テーブルを作成する（所要目安: 約15〜25秒）
--       実務でも最初にこのクリーン層を確定させることで、以降の分析・検索・要約に英語や生 PII が混入するのを防ぐ。
CREATE OR REPLACE TABLE tb_101.analytics.tokyo_reviews_clean
    COMMENT = 'Silver(Clean): 東京 2022H2 レビュー300件を日本語統一（AI_TRANSLATE）＋個人情報マスク（AI_REDACT）したテーブル'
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
        -- もともと日本語（270件）は翻訳せず原文のまま通し、英語（30件）のみ AI_TRANSLATE を実行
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
    AI_REDACT(review_ja)::VARCHAR AS redacted_review_ja
FROM translated;

-- 確認①: 元英語レビューもすべて日本語（redacted_review_ja）に統一されている
SELECT
    review_id,
    language,
    truck_brand_name,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE language = 'en'
ORDER BY review_id
LIMIT 5;

-- 確認②: 氏名・携帯番号・メールだけが伏せ字になり、クレームの文脈はそのまま残っている
SELECT
    review_id,
    truck_brand_name,
    review_ja,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE review_ja <> redacted_review_ja
ORDER BY review_id;


-- ============================================================
-- 2. Silver+（Enrich）— AI_FILTER ＋ AI_CLASSIFY を1クエリで同時適用する
-- ============================================================
-- 1つの SELECT クエリの中で、複数の AI 関数を同時に並べて使える。
-- ここでは役割（軸）をきれいに2つに分ける:
--   • AI_FILTER   : 評価の向き（クレーム・不満を含むか TRUE / FALSE）
--   • AI_CLASSIFY : 話題の領域（何についての言及か 5カテゴリ）
-- ※ 1つの AI_CLASSIFY に 'Positive' と話題を混ぜると、「料理が美味しかった」のような称賛も
--    'Food Quality' に入ってしまいクレームと区別できなくなるため、2関数で軸を分離する。

-- [2-a] まず代表的な8件で AI_FILTER と AI_CLASSIFY の出力を同時に確認する
SELECT
    review_id,
    truck_brand_name,
    AI_FILTER(
        PROMPT('このレビューは料理・待ち時間・接客・設備・価格などに対する不満やクレームを含みますか？ {0}', redacted_review_ja)
    ) AS is_complaint,
    AI_CLASSIFY(
        redacted_review_ja,
        ['Food Quality', 'Wait Time', 'Staff Service', 'Hygiene & Equipment', 'Pricing']
    ):labels[0]::STRING AS category,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_clean
WHERE review_id IN (200001, 200003, 200026, 200062, 200091, 200169, 200237, 200276)
ORDER BY review_id;

-- [2-b] 全300件に AI_FILTER ＋ AI_CLASSIFY を1クエリで適用し、Silver+（Enrich）テーブルを作成する（所要目安: 約25〜45秒）
CREATE OR REPLACE TABLE tb_101.analytics.tokyo_reviews_enriched
    COMMENT = 'Silver+(Enrich): AI_FILTER（クレーム判定）＋ AI_CLASSIFY（話題5カテゴリ）を全300件に付与したテーブル'
AS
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
    AI_FILTER(
        PROMPT('このレビューは料理・待ち時間・接客・設備・価格などに対する不満やクレームを含みますか？ {0}', redacted_review_ja)
    ) AS is_complaint,
    AI_CLASSIFY(
        redacted_review_ja,
        ['Food Quality', 'Wait Time', 'Staff Service', 'Hygiene & Equipment', 'Pricing']
    ):labels[0]::STRING AS category
FROM tb_101.analytics.tokyo_reviews_clean;

-- 付与された構造化タグと、次の Step 3 で構造化データと JOIN するキー列（order_id / truck_id / customer_id）を確認
SELECT
    review_id,
    order_id,
    truck_id,
    customer_id,
    truck_brand_name,
    is_complaint,
    category,
    redacted_review_ja
FROM tb_101.analytics.tokyo_reviews_enriched
ORDER BY review_id
LIMIT 10;


-- ============================================================
-- 3. 【山場】Gold（構造化 JOIN）— 真因とリスク LTV を突き止める
-- ============================================================
-- AI で構造化した口コミテーブル（tokyo_reviews_enriched）を、
-- 社内の既存構造化データ（注文・トラック・オーナー・出店場所・顧客 LTV ビュー）と JOIN して Gold テーブルを作る。
-- ★ 4-2 の Cortex Search / Semantic View / Dashboard 2.0 / Cortex Agent すべてがこのテーブルを共通参照する。

-- [3-a] AI タグ付きレビュー × 構造化マスタ / 顧客 LTV ビューの統合テーブルを作成
CREATE OR REPLACE TABLE tb_101.analytics.tokyo_voice_x_sales
    COMMENT = 'Gold(4-1成果物): 日本語統一・PIIマスク済みレビュー + AI分類タグ + 構造化マスタ/顧客LTVの統合テーブル（東京2022H2・300件）'
AS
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
    -- 既存の顧客 LTV ビュー（setup.sql で作成済み）から累計売上・注文数・VIP フラグを取得
    cl.lifetime_ltv_usd,
    cl.lifetime_orders,
    COALESCE(cl.is_vip, FALSE)                                                      AS is_vip,
    -- 2022年7〜9月の当該注文が最終注文（10月以降に再来店なし）なら離反フラグを TRUE に設定
    COALESCE(oh.order_ts = cl.last_order_ts AND r.date < '2022-10-01', FALSE)       AS is_churned_after_review,
    r.review_raw,
    r.review_ja,
    r.redacted_review_ja,
    r.is_complaint,
    r.category
FROM tb_101.analytics.tokyo_reviews_enriched r
JOIN tb_101.raw_pos.order_header oh
  ON r.order_id = oh.order_id
JOIN tb_101.raw_pos.truck t
  ON r.truck_id = t.truck_id
LEFT JOIN tb_101.raw_pos.franchise f
  ON t.franchise_id = f.franchise_id
LEFT JOIN tb_101.raw_pos.location l
  ON oh.location_id = l.location_id
LEFT JOIN tb_101.harmonized.tokyo_customer_ltv_v cl
  ON r.customer_id = cl.customer_id;

-- [3-b] まず「ブランド × シフト帯別」のクレーム率を集計してみる
SELECT
    truck_brand_name,
    COUNT_IF(shift_band = '朝〜昼')                                                             AS morning_reviews,
    ROUND(COUNT_IF(shift_band = '朝〜昼' AND is_complaint) * 100.0
          / NULLIF(COUNT_IF(shift_band = '朝〜昼'), 0), 1)                                      AS morning_complaint_pct,
    COUNT_IF(shift_band = '夕方〜夜')                                                           AS evening_reviews,
    ROUND(COUNT_IF(shift_band = '夕方〜夜' AND is_complaint) * 100.0
          / NULLIF(COUNT_IF(shift_band = '夕方〜夜'), 0), 1)                                    AS evening_complaint_pct
FROM tb_101.analytics.tokyo_voice_x_sales
GROUP BY truck_brand_name
ORDER BY evening_complaint_pct DESC, evening_reviews DESC;

-- 疑問:
-- The Mac Shack / Kitakata Ramen Bar / The Mega Melt の3ブランドだけ「夕方〜夜」のクレーム率が突出して高い（約80%）。
-- なぜ料理ジャンルが全く異なる3ブランドで、同時に夜だけ問題が起きているのか？
-- 同じ統合テーブルの切り口を「オーナー × 車両タイプ × シフト帯」に変えて確認する。

-- [3-c]【山場クエリ】オーナー × 車両タイプ × シフト帯別の担当ブランド・クレーム率・リスク LTV・離反顧客数
SELECT
    franchise_id,
    franchise_owner,
    vehicle_type,
    shift_band,
    -- [3-b] で問題が見えた3ブランドが誰の配下にあるかを一覧表示して真因を可視化
    LISTAGG(DISTINCT truck_brand_name, ', ') WITHIN GROUP (ORDER BY truck_brand_name) AS brands,
    COUNT(*)                                                                           AS review_cnt,
    ROUND(COUNT_IF(is_complaint) * 100.0 / COUNT(*), 1)                                AS complaint_rate_pct,
    COUNT_IF(is_complaint AND is_vip)                                                  AS complaint_vip_cnt,
    COUNT_IF(is_complaint AND is_churned_after_review)                                 AS churned_after_complaint_cnt,
    ROUND(SUM(IFF(is_complaint, ZEROIFNULL(lifetime_ltv_usd), 0)), 0)                  AS at_risk_ltv_usd
FROM tb_101.analytics.tokyo_voice_x_sales
GROUP BY franchise_id, franchise_owner, vehicle_type, shift_band
ORDER BY at_risk_ltv_usd DESC;

-- 発見:
-- brands 列を見ると、[3-b] でバラバラに見えていた3ブランド（Kitakata Ramen Bar / The Mac Shack / The Mega Melt）は
-- すべて同一フランチャイズオーナー「#181 Edward Clark」が運営する非 EV トラックだったことが一目で判明！
-- ・Edward Clark（非EV）・夕方〜夜: クレーム率・リスク LTV・VIP クレーム・離反顧客数が突出
-- ・Edward Clark（非EV）・朝〜昼  : クレーム率は低く離反も少ない（昼シフトは問題なし）
-- ・Laura Perez（EV）・夕方〜夜   : 同じ夜間帯でも EV＋複数名体制で安定しており低クレーム

-- [3-d] 対照的な2オーナー（Edward Clark vs Laura Perez）のクレームカテゴリ内訳比較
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

-- 観察と次の疑問:
-- ・Edward Clark（非EV）・夕方〜夜は、Hygiene & Equipment / Wait Time / Food Quality / Staff Service の
--   4カテゴリにクレームが集中している（同じオーナーの朝〜昼や、Laura Perez の夕方〜夜ではほぼゼロ）。
-- ・疑問: 同じオーナー・同じメニューなのに、なぜ夜だけ Food Quality のクレームまで跳ねているのか？
--   タグ集計だけでは「味付けの問題か、現場運営による提供品質の劣化か」までは分からないため、
--   次の Step 4 でレビュー本文そのものを AI_AGG で集約して中身を確かめる。


-- ============================================================
-- 4. 活用 — AI_AGG で現場の具体原因を特定 ＋ CoCo で役員向け HTML レポート生成
-- ============================================================
-- [3-d] で見えた「#181 Edward Clark × 夕方〜夜」のクレーム（PIIマスク済み日本語本文）を AI_AGG で一括集約し、
-- 実際に現場で何が起きているのか（例: 保温器故障やワンオペ待ちによる冷め・ぬるさ等）を突き止め、
-- 根本原因3つと来週から現場で実行できる改善アクションを日本語で提案させる。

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
   - Edward Clark と Laura Perez のシフト帯別・クレームカテゴリ内訳（category 列。夜シフトだけで複数カテゴリが突出している構造の可視化）
3. クレーム後に離反した高LTV顧客（VIP）の優先フォローリスト上位5件（即座のリカバリー対象を示す。必ず日本語統一・PIIマスク済みの redacted_review_ja 列を使用）
4. AI_AGG で集約した Edward Clark 夜シフト向けの具体的な改善アクション3点（来週から現場で動く打ち手の合意用）

デザイン: 白背景ベースのクリーンなビジネスレポート調（アクセントカラー #29B5E8）。日本語で作成してください。
--------------------------------------------------------------------------------------------------*/


-- ============================================================
-- Appendix. CREATE AI FUNCTION — AI_FILTER ＋ AI_CLASSIFY を1つのカスタム AI 関数にまとめる
-- ============================================================
-- 時間がある方向けの応用ステップ（4-2 Step 5 の継続運用デモでも使用）。
-- Step 2 で並べた AI_FILTER と AI_CLASSIFY を CREATE AI FUNCTION で1つの関数として登録しておくと、
--   • 翌月の新着レビュー処理でも「1行の関数呼び出し」で同じ判定・分類基準を再利用できる
--   • RBAC 権限管理や、将来の精度評価・コスト最適化（Cortex AI Function Studio）の対象にできる

CREATE OR REPLACE AI FUNCTION tb_101.analytics.enrich_truck_review(review_ja VARCHAR)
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

-- サンプル3件で1行呼び出しの動作を確認
WITH sample_result AS (
    SELECT
        review_id,
        truck_brand_name,
        tb_101.analytics.enrich_truck_review(redacted_review_ja) AS ai,
        redacted_review_ja
    FROM tb_101.analytics.tokyo_reviews_clean
    WHERE review_id IN (200001, 200003, 200276)
)
SELECT
    review_id,
    truck_brand_name,
    ai:is_complaint::BOOLEAN AS is_complaint,
    ai:category::STRING      AS category,
    redacted_review_ja
FROM sample_result
ORDER BY review_id;
