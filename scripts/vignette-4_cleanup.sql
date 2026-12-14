/***************************************************************************************************
Asset:        Zero to Snowflake - Vignette 4 クリーンアップ
Version:      v1
Copyright(c): 2026 Snowflake Inc. All rights reserved.

目的:
  scripts/vignette-4_1.sql / vignette-4_2.sql が作成した Snowflake オブジェクトを
  依存関係の安全な順で削除し、ハンズオン環境を第4章実行前の状態に戻す。

実行タイミング:
  - 第4章をやり直したいとき
  - アカウント内の第4章成果物だけを片付けたいとき

前提条件:
  - setup.sql 実行済み（ロール tb_data_engineer / ウェアハウス tb_de_wh が利用可能）
  - 第4章で付与済みの権限（CREATE AGENT / CREATE CORTEX SEARCH SERVICE /
    CREATE SEMANTIC VIEW / Snowflake Intelligence MODIFY 等）が残っていること

削除対象（このスクリプトが DROP するオブジェクト）:
  4-2:
    - AGENT            tb_101.semantic_layer.tokyo_voice_bi_agent
      （Snowflake Intelligence からの登録解除を含む）
    - CORTEX SEARCH    tb_101.analytics.tokyo_review_search
    - SEMANTIC VIEW    tb_101.semantic_layer.tokyo_voice_sales_sv
    - AI FUNCTION      tb_101.analytics.analyze_truck_review(VARCHAR)
  4-1:
    - VIEW             tb_101.analytics.tokyo_voice_kpis
    - VIEW             tb_101.analytics.tokyo_voice_owner_shift_summary
    - VIEW             tb_101.analytics.tokyo_voice_category_summary
    - VIEW             tb_101.analytics.tokyo_voice_x_sales_v
    - TABLE            tb_101.analytics.tokyo_voice_x_sales
    - TABLE            tb_101.analytics.tokyo_reviews_enriched

削除しないもの（setup.sql / Vignette 1〜3 / 共有基盤）:
  - データベース tb_101 および各スキーマそのもの
  - raw_pos / raw_customer / raw_support / harmonized 配下のデモデータ・ビュー
  - semantic_layer.orders_v / customer_loyalty_metrics_v
  - ロール・ウェアハウス・コンピュートプール・ガバナンスポリシー
  - snowflake_intelligence データベース本体や SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT 自体
  - Workspaces 上のファイル成果物（.html / .dash）※リポジトリ／Workspace 側で管理

補足:
  - すべて IF EXISTS（または失敗しても続行可能な手続き）で冪等。
  - 旧版 Vignette 4 のレガシー名が残っている場合に備え、末尾で IF EXISTS 削除する。
***************************************************************************************************/

-- ============================================================
-- 0. セッションコンテキスト
-- ============================================================

USE ROLE tb_data_engineer;
USE DATABASE tb_101;
USE WAREHOUSE tb_de_wh;

ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1,"minor":5},"attributes":{"is_quickstart":1,"source":"tastybytes","vignette":"cortex_ai_cleanup_4"}}';


-- ============================================================
-- 1. Cortex Agent — Snowflake Intelligence 登録解除 → DROP
-- ============================================================
-- Agent は Search / Semantic View を参照するため、依存先より先に外す。
-- REMOVE AGENT は「未登録」のときエラーになることがあるため、例外を握りつぶして冪等にする。

EXECUTE IMMEDIATE $$
BEGIN
  BEGIN
    ALTER SNOWFLAKE INTELLIGENCE SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT
      REMOVE AGENT tb_101.semantic_layer.tokyo_voice_bi_agent;
  EXCEPTION
    WHEN OTHER THEN
      -- 未登録・権限不足・既に解除済みなどで失敗してもクリーンアップを継続
      NULL;
  END;
END;
$$;

DROP AGENT IF EXISTS tb_101.semantic_layer.tokyo_voice_bi_agent;


-- ============================================================
-- 2. Cortex Search Service
-- ============================================================

DROP CORTEX SEARCH SERVICE IF EXISTS tb_101.analytics.tokyo_review_search;


-- ============================================================
-- 3. Semantic View（Cortex Analyst の公式指標辞書）
-- ============================================================

DROP SEMANTIC VIEW IF EXISTS tb_101.semantic_layer.tokyo_voice_sales_sv;


-- ============================================================
-- 4. カスタム AI FUNCTION（CREATE AI FUNCTION）
-- ============================================================
-- 引数シグネチャを明示してオーバーロードを特定する。
-- 環境により DROP AI FUNCTION / DROP FUNCTION のどちらかが通るため両方を試す。

EXECUTE IMMEDIATE $$
BEGIN
  BEGIN
    DROP AI FUNCTION IF EXISTS tb_101.analytics.analyze_truck_review(VARCHAR);
  EXCEPTION
    WHEN OTHER THEN
      BEGIN
        DROP FUNCTION IF EXISTS tb_101.analytics.analyze_truck_review(VARCHAR);
      EXCEPTION
        WHEN OTHER THEN
          NULL;
      END;
  END;
END;
$$;


-- ============================================================
-- 5. 可視化用サマリー VIEW → 統合テーブルのエイリアス VIEW
-- ============================================================
-- ビューを先に落としてからベーステーブルを落とす。

DROP VIEW IF EXISTS tb_101.analytics.tokyo_voice_kpis;
DROP VIEW IF EXISTS tb_101.analytics.tokyo_voice_owner_shift_summary;
DROP VIEW IF EXISTS tb_101.analytics.tokyo_voice_category_summary;
DROP VIEW IF EXISTS tb_101.analytics.tokyo_voice_x_sales_v;


-- ============================================================
-- 6. 4-1 成果テーブル
-- ============================================================
-- tokyo_voice_x_sales は CHANGE_TRACKING 有効だが、DROP TABLE で問題なく削除できる。

DROP TABLE IF EXISTS tb_101.analytics.tokyo_voice_x_sales;
DROP TABLE IF EXISTS tb_101.analytics.tokyo_reviews_enriched;


-- ============================================================
-- 7.（任意）旧版 Vignette 4 のレガシー名が残っている場合の掃除
-- ============================================================
-- 現行 scripts/vignette-4_*.sql では作成しないが、過去リビジョンを実行した環境向け。

DROP AGENT IF EXISTS tb_101.semantic_layer.tasty_bytes_bi_agent;
DROP AGENT IF EXISTS tb_101.semantic_layer.TASTY_BYTES_BI_AGENT;

DROP CORTEX SEARCH SERVICE IF EXISTS tb_101.harmonized.tasty_bytes_review_search;
DROP CORTEX SEARCH SERVICE IF EXISTS tb_101.harmonized.TASTY_BYTES_REVIEW_SEARCH;

DROP SEMANTIC VIEW IF EXISTS tb_101.semantic_layer.tasty_bytes_business_analytics;
DROP SEMANTIC VIEW IF EXISTS tb_101.semantic_layer.TASTY_BYTES_BUSINESS_ANALYTICS;

DROP TABLE IF EXISTS tb_101.analytics.kitakata_reviews_analysis;


-- ============================================================
-- 8. 確認クエリ（残存チェック）
-- ============================================================
-- 第4章のテーブル／ビューが残っていれば行が返る。クリーンなら 0 行。

SELECT table_schema, table_name, table_type
FROM tb_101.information_schema.tables
WHERE table_schema IN ('ANALYTICS', 'SEMANTIC_LAYER', 'HARMONIZED')
  AND UPPER(table_name) IN (
        'TOKYO_REVIEWS_ENRICHED',
        'TOKYO_VOICE_X_SALES',
        'TOKYO_VOICE_X_SALES_V',
        'TOKYO_VOICE_KPIS',
        'TOKYO_VOICE_OWNER_SHIFT_SUMMARY',
        'TOKYO_VOICE_CATEGORY_SUMMARY',
        'KITAKATA_REVIEWS_ANALYSIS'
      )
ORDER BY table_schema, table_name;

-- Agent / Search / Semantic View / AI Function は INFORMATION_SCHEMA に出ないことがあるため、
-- Snowsight のオブジェクトブラウザ、または次を手動確認:
--   SHOW AGENTS IN SCHEMA tb_101.semantic_layer;
--   SHOW CORTEX SEARCH SERVICES IN SCHEMA tb_101.analytics;
--   SHOW SEMANTIC VIEWS IN SCHEMA tb_101.semantic_layer;
--   SHOW FUNCTIONS LIKE 'ANALYZE_TRUCK_REVIEW' IN SCHEMA tb_101.analytics;


-- ============================================================
-- 完了メッセージ
-- ============================================================
SELECT 'Vignette 4 cleanup complete. Shared setup / Vignette 1-3 objects were preserved.' AS status;

/*
  Workspaces 成果物について:
    - scripts/vignette-4_1_tokyo_briefing.html
    - scripts/tokyo_voice_x_sales.dash
  は Git / Workspaces 上のファイルであり、本 SQL では削除しない。
  アカウントに Publish した Report / Dashboard アーティファクトがある場合は
  Snowsight の Artifacts UI から別途削除すること。

  再実行:
    scripts/vignette-4_1.sql → （任意）HTML レポート → scripts/vignette-4_2.sql
*/
