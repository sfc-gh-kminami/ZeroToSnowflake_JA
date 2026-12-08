Original (English): https://www.snowflake.com/en/developers/guides/zero-to-snowflake/

# Zero to Snowflake

## 概要

![./assets/zts_header.png](./assets/zts_header.png)

### 概要

Zero to Snowflake クイックスタートへようこそ！
このガイドは、Snowflake AI Data Cloud の主要な領域を網羅した総合的なハンズオンです。仮想ウェアハウスとデータ変換の基礎から始まり、自動化されたデータパイプラインを構築します。その後、Snowflake Cortex AI 関数を使った簡単な SQL コマンドで顧客レビューのセンチメント分析を即座に行い、Cortex Search でインテリジェントなテキスト検索を行い、Cortex Analyst による会話形式のビジネスインテリジェンスを活用する方法を学びます。最後に、強力なガバナンス制御でデータを保護し、シームレスなデータコラボレーションを通じて分析を強化する方法を学びます。

これらの概念は、架空のフードトラック企業「Tasty Bytes」のサンプルデータセットを使って適用し、データ運用の改善と効率化を図ります。このデータセットをいくつかのワークロード別シナリオで探索し、Snowflake がビジネスにもたらすメリットを実証します。

### Tasty Bytes とは？

![./assets/whoistb_ja.png](./assets/whoistb_ja.png)

私たちのミッションは、地元ベンダーの新鮮な食材を重視しながら、便利でコスト効果の高い方法でユニークで高品質な食の選択肢を提供することです。そのビジョンは、カーボンフットプリントゼロで世界最大のフードトラックネットワークになることです。

### 前提条件

 - Snowflake のブラウザベースの Web Interface である Snowsight へアクセスできる [ブラウザ](https://docs.snowflake.com/ja/user-guide/setup?_fsi=6tNBra0z&_fsi=6tNBra0z#browser-requirements)
 - Enterprise または Business Critical の Snowflake アカウント
 - Snowflake アカウントをお持ちでない場合は、[30日間無料トライアルアカウントにサインアップ](https://signup.snowflake.com/)してください。サインアップ時は Enterprise エディションを選択してください。[Snowflake クラウド/リージョン](https://docs.snowflake.com/ja/user-guide/intro-regions?_fsi=6tNBra0z&_fsi=6tNBra0z)はいずれでも構いません。
 - 登録後、アクティベーションリンクと Snowflake アカウント URL が記載されたメールが届きます。

> **Edition について:** 自動分類・マスキングポリシー・行アクセスポリシーを扱う「Horizon によるガバナンス」の章は Enterprise Edition 以上が必要です。Standard で作成すると当該章が実行できません。

### 学習内容

  - **Vignette 1: Snowflake 入門:** 仮想ウェアハウス、キャッシュ、クローニング、タイムトラベルの基礎。
  - **Vignette 2: シンプルなデータパイプライン:** ダイナミックテーブルを使った半構造化データの取り込みと変換方法。
  - **Vignette 3: Horizon によるガバナンス:** ロール、分類、マスキング、行アクセスポリシーでデータを保護する方法。
  - **Vignette 4: Snowflake Cortex AI:** 実験、スケーラブルな分析、AI 支援開発、会話型ビジネスインテリジェンスのために Snowflake の包括的な AI 機能を活用する方法。
  - **Vignette 5: アプリとコラボレーション:** Snowflake マーケットプレイスを活用して、内部データをサードパーティデータセットで強化する方法。

> 「（任意）」と記した節は、時間に余裕がある場合またはハンズオン後にご自身のペースでお試しいただけます。

### 構築するもの

  - Snowflake コアプラットフォームの包括的な理解。
  - 設定済みの仮想ウェアハウス。
  - ダイナミックテーブルを使った自動化 ELT パイプライン。
  - Snowflake AI を活用した完全なインテリジェント顧客分析プラットフォーム。
  - ロールとポリシーを使った堅牢なデータガバナンスフレームワーク。
  - ファーストパーティとサードパーティのデータを組み合わせた強化された分析ビュー。

## セットアップ

### **概要**

このガイドでは、<a href="https://app.snowflake.com/_deeplink/#/workspaces?utm_source=snowflake-devrel&utm_medium=developer-guides&utm_content=zero-to-snowflake&utm_cta=developer-guides-deeplink" class="_deeplink">Snowflake Workspaces</a> を使用して、このコースに必要なすべての SQL スクリプトを整理・編集・実行します。セットアップ用と各ビネット用に専用の SQL ファイルを作成します。これによりコードが整理され、管理が容易になります。

最初の SQL ファイルの作成方法、必要なセットアップコードの追加方法、および実行方法を説明します。

> **実行順序に注意:** 必ず **ステップ 2 の `setup.sql` を先に実行**してから、ステップ 3 の Git ワークスペースを作成してください。`setup.sql` が Git 連携に必要な `GIT_API_INTEGRATION` を作成するため、順序を逆にするとワークスペース作成に失敗します。

### **ステップ 1 - セットアップ SQL ファイルの作成**

まず、セットアップスクリプトを置く場所が必要です。

1. **<a href="https://app.snowflake.com/_deeplink/#/workspaces?utm_source=snowflake-devrel&utm_medium=developer-guides&utm_content=zero-to-snowflake&utm_cta=developer-guides-deeplink" class="_deeplink">Workspaces</a> に移動:** Snowflake UI の左側ナビゲーションメニューで **Projects** » **<a href="https://app.snowflake.com/_deeplink/#/workspaces?utm_source=snowflake-devrel&utm_medium=developer-guides&utm_content=zero-to-snowflake-deeplink" class="_deeplink">Workspaces</a>** をクリックします。これがすべての SQL ファイルの中心的なハブです。
2. **新しい SQL ファイルの作成:** <a href="https://app.snowflake.com/_deeplink/#/workspaces?utm_source=snowflake-devrel&utm_medium=developer-guides&utm_content=zero-to-snowflake&utm_cta=developer-guides-deeplink" class="_deeplink">Workspaces</a> エリアの左上にある **+ Add New** ボタンを見つけてクリックし、**SQL File** を選択します。これにより新しい空の SQL ファイルが生成されます。
3. **SQL ファイルのリネーム:** 新しい SQL ファイルは作成されたタイムスタンプに基づく名前になっています。**Zero To Snowflake - Setup** などのわかりやすい名前を付けてください。

### **ステップ 2 - セットアップスクリプトの追加と実行**

SQL ファイルができたので、セットアップ SQL を追加して実行します。

1. **SQL コードのコピー:** **[セットアップファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/setup.sql)** のリンクをクリックし、クリップボードにコピーします。
2. **SQL ファイルへの貼り付け:** Snowflake の Zero To Snowflake Setup SQL ファイルに戻り、スクリプト全体をエディタに貼り付けます。
3. **スクリプトの実行:** SQL ファイル内のすべてのコマンドを順次実行するには、エディタ左上にある **「Run All」** ボタンをクリックします。これにより、以降のビネットに必要なロール、スキーマ、ウェアハウスの作成などのセットアップ処理がすべて実行されます。

![./assets/create_a_worksheet.gif](./assets/create_a_worksheet.gif)

> **「∨」→「すべて実行 (Run All)」を使用してください。** 1 文ずつ実行すると途中で止まり、以降の章が動作しません。

### **ステップ 3 - Git ワークスペースの作成**

`setup.sql` の実行が完了したら、各章の SQL やデータをまとめて取得できるよう、このリポジトリを Git ワークスペースとしてリンクします。

1. Workspaces 画面上部の **+ Add New** をマウスオーバーして選択します。
2. 最下部の **Git Repository**（Git ワークスペース）を選択します。
3. 以下のパラメータを入力します。

| 項目 | 入力値 |
| --- | --- |
| リポジトリ URL | `https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA` |
| ワークスペース名 | `ZeroToSnowflake_JA` |
| API 統合 | `GIT_API_INTEGRATION` |
| アクセス | **パブリックリポジトリ** を選択 |

4. **作成** を選択します。リポジトリ内のファイルがワークスペースに表示されれば成功です。

このワークスペースを開くとリポジトリ同梱の `AGENTS.md` が自動的に読み込まれ、CoCo が本ハンズオンのオブジェクトを壊さないよう制御されます。

### **今後の作業について**

新しい SQL ファイルを作成するプロセスは、このコースの以降のすべてのビネットで使用するまったく同じワークフローです。

各新しいビネットでは以下を行います：

1. **新しい** SQL ファイルを作成する。
2. わかりやすい名前を付ける（例：Vignette 1 - Getting Started with Snowflake）。
3. そのビネット用の SQL スクリプトをコピーして貼り付ける。
4. 各 SQL ファイルには、手順に沿って進めるために必要なすべての指示とコマンドが含まれています。

<!-- end list -->

## Snowflake 入門
![./assets/getting_started_header.png](./assets/getting_started_header.png)

### 概要

このビネットでは、仮想ウェアハウスの探索、クエリ結果キャッシュの活用、基本的なデータ変換の実行、タイムトラベルによるデータリカバリの活用、リソースモニターとバジェットによるアカウントの監視を通じて、Snowflake のコアコンセプトを学びます。

### 学習内容
- 仮想ウェアハウスの作成、設定、スケーリング方法。
- クエリ結果キャッシュの活用方法。
- 開発用にゼロコピークローニングを使用する方法。
- データの変換とクリーニング方法。
- UNDROP を使用してドロップされたテーブルを即座に復元する方法。
- リソースモニターの作成と適用方法。
- コストを監視するためのバジェット作成方法。
- ユニバーサルサーチを使用してオブジェクトや情報を検索する方法。

### 構築するもの
- Snowflake 仮想ウェアハウス
- ゼロコピークローンを使用したテーブルの開発コピー
- リソースモニター
- バジェット

### SQL コードを取得して SQL ファイルに貼り付けます。

**この[ファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/vignette-1.sql)の SQL コードをコピーして、Snowflake の新しい SQL ファイルに貼り付けて進めてください。SQL ファイルの最後まで到達したら、「シンプルなデータパイプライン」の章に進んでください。**

### 仮想ウェアハウスと設定


#### 概要

仮想ウェアハウスは、Snowflake データの分析を実行できる動的でスケーラブルかつコスト効果の高いコンピューティングパワーです。その目的は、基礎となる技術的な詳細を気にすることなく、すべてのデータ処理ニーズを処理することです。

#### ステップ 1 - コンテキストの設定

まず、セッションコンテキストを設定します。クエリを実行するには、SQL ファイル上部の 3 つのクエリをハイライトして「► Run」ボタンをクリックします。

```sql
ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1, "minor":1},"attributes":{"is_quickstart":1, "source":"tastybytes", "vignette": "getting_started_with_snowflake"}}';

USE DATABASE tb_101;
USE ROLE accountadmin;
```

#### ステップ 2 - ウェアハウスの作成

最初のウェアハウスを作成しましょう！このコマンドは、最初はサスペンド状態の新しい X-Small ウェアハウスを作成します。

```sql
CREATE OR REPLACE WAREHOUSE my_wh
    COMMENT = 'My TastyBytes warehouse'
    WAREHOUSE_TYPE = 'standard'
    WAREHOUSE_SIZE = 'xsmall'
    MIN_CLUSTER_COUNT = 1
    MAX_CLUSTER_COUNT = 2
    SCALING_POLICY = 'standard'
    AUTO_SUSPEND = 60
    INITIALLY_SUSPENDED = true
    AUTO_RESUME = false;
```

> **仮想ウェアハウス**: 仮想ウェアハウス（単に「ウェアハウス」とも呼ばれます）は、Snowflake のコンピューティングリソースのクラスターです。ウェアハウスはクエリ、DML 操作、データロードに必要です。詳細については[ウェアハウスの概要](https://docs.snowflake.com/ja/user-guide/warehouses-overview)を参照してください。

#### ステップ 3 - ウェアハウスの使用と再開

ウェアハウスができたので、セッションのアクティブウェアハウスとして設定する必要があります。次のステートメントを実行します。

```sql
USE WAREHOUSE my_wh;
```

以下のクエリを実行しようとすると失敗します。ウェアハウスがサスペンド状態で、`AUTO_RESUME` が有効になっていないためです。
```sql
SELECT * FROM raw_pos.truck_details;
```

ウェアハウスを再開し、今後は自動再開するように設定しましょう。
```sql
ALTER WAREHOUSE my_wh RESUME;
ALTER WAREHOUSE my_wh SET AUTO_RESUME = TRUE;
```

もう一度クエリを試してください。今度は正常に実行されるはずです。

```sql
SELECT * FROM raw_pos.truck_details;
```

#### ステップ 4 - ウェアハウスのスケーリング

Snowflake のウェアハウスは弾力性を持つよう設計されています。より集中的なワークロードに対応するために、ウェアハウスをオンザフライでスケールアップできます。ウェアハウスを X-Large にスケールアップしましょう。

```sql
ALTER WAREHOUSE my_wh SET warehouse_size = 'XLarge';
```

> **補足 - Adaptive Compute（一般提供 / GA）**: ウェアハウスサイズの選択が不要な **Adaptive Compute** が GA として提供されています。ワークロードに応じてコンピュートリソースを自動的に最適化するため、サイズ選択の手間がなくなります。
>
> Adaptive Compute は **Adaptive Warehouse** を通じて利用します。Adaptive Warehouse では、ウェアハウスサイズ、マルチクラスター設定、Query Acceleration Service の設定、自動サスペンド／レジュームのポリシーを管理する必要がなくなります。
>
> ```sql
> -- 新規作成
> CREATE ADAPTIVE WAREHOUSE my_adaptive_wh;
>
> -- 既存の標準ウェアハウスから変換（ダウンタイムなし）
> ALTER WAREHOUSE my_wh SET warehouse_type = 'ADAPTIVE';
> ```
>
> 利用には Enterprise Edition 以上、かつ対応リージョンであることが必要です。詳細は[公式ドキュメント](https://docs.snowflake.com/ja/user-guide/warehouses-adaptive)を参照してください。

より大きなウェアハウスで、トラックブランドごとの総売上を計算するクエリを実行しましょう。

```sql
SELECT
    o.truck_brand_name,
    COUNT(DISTINCT o.order_id) AS order_count,
    SUM(o.price) AS total_sales
FROM analytics.orders_v o
GROUP BY o.truck_brand_name
ORDER BY total_sales DESC;
```

### クエリ結果キャッシュ


#### 概要

ここは Snowflake のもう一つの強力な機能「クエリ結果キャッシュ」を示すのに最適な場所です。「トラックごとの売上」クエリを最初に実行したとき、数秒かかったかもしれません。まったく同じクエリを再度実行すると、結果はほぼ即座に返されます。これは、クエリ結果が Snowflake のクエリ結果キャッシュにキャッシュされているためです。

#### ステップ 1 - クエリの再実行

前のステップと同じ「トラックごとの売上」クエリを実行します。クエリ詳細ペインで実行時間に注目してください。大幅に速くなっているはずです。

```sql
SELECT
    o.truck_brand_name,
    COUNT(DISTINCT o.order_id) AS order_count,
    SUM(o.price) AS total_sales
FROM analytics.orders_v o
GROUP BY o.truck_brand_name
ORDER BY total_sales DESC;
```
![assets/vignette-1/query_result_cache.png](assets/vignette-1/query_result_cache.png)

> **クエリ結果キャッシュ**: クエリの結果は 24 時間保持されます。結果キャッシュのヒットにはほとんどコンピューティングリソースが必要ないため、頻繁に実行されるレポートやダッシュボードに最適です。キャッシュはクラウドサービス層に存在し、アカウント内のすべてのユーザーとウェアハウスからグローバルにアクセス可能です。詳細については[永続化されたクエリ結果の使用に関するドキュメント](https://docs.snowflake.com/ja/user-guide/querying-persisted-results)を参照してください。

#### ステップ 2 - スケールダウン

これからは小さなデータセットを扱うため、クレジットを節約するためにウェアハウスを X-Small にスケールダウンできます。

```sql
ALTER WAREHOUSE my_wh SET warehouse_size = 'XSmall';
```

### 基本的な変換テクニック


#### 概要

このセクションでは、データをクリーンにするための基本的な変換テクニックと、開発環境を作成するためのゼロコピークローニングを紹介します。フードトラックのメーカーを分析することが目標ですが、このデータは現在 `VARIANT` カラム内にネストされています。

#### ステップ 1 - ゼロコピークローンを使った開発テーブルの作成

まず `truck_build` カラムを確認しましょう。
```sql
SELECT truck_build FROM raw_pos.truck_details;
```
このテーブルには各トラックのメーカー、モデル、年式のデータが含まれていますが、VARIANT と呼ばれる特殊なデータ型にネスト（埋め込み）されています。このカラムに対して操作を実行してこれらの値を抽出できますが、まず開発用コピーを作成します。

`truck_details` テーブルの開発コピーを作成しましょう。Snowflake のゼロコピークローニングを使うと、追加ストレージを使用せずに即座にテーブルの完全な独立コピーを作成できます。

```sql
CREATE OR REPLACE TABLE raw_pos.truck_dev CLONE raw_pos.truck_details;
```

> **[ゼロコピークローニング](https://docs.snowflake.com/ja/user-guide/object-clone)**: クローニングはストレージを複製せずにデータベースオブジェクトのコピーを作成します。オリジナルまたはクローンのどちらかに加えられた変更は新しいマイクロパーティションとして保存され、もう一方のオブジェクトには影響しません。

#### ステップ 2 - 新しいカラムの追加とデータの変換

安全な開発テーブルができたので、`year`、`make`、`model` のカラムを追加します。次に、`truck_build` の `VARIANT` カラムからデータを抽出して新しいカラムに入力します。

```sql
-- 新しいカラムを追加
ALTER TABLE raw_pos.truck_dev ADD COLUMN IF NOT EXISTS year NUMBER;
ALTER TABLE raw_pos.truck_dev ADD COLUMN IF NOT EXISTS make VARCHAR(255);
ALTER TABLE raw_pos.truck_dev ADD COLUMN IF NOT EXISTS model VARCHAR(255);

-- データを抽出して更新
UPDATE raw_pos.truck_dev
SET 
    year = truck_build:year::NUMBER,
    make = truck_build:make::VARCHAR,
    model = truck_build:model::VARCHAR;
```

#### ステップ 3 - データのクリーニング

トラックメーカーの分布を確認するクエリを実行しましょう。

```sql
SELECT 
    make,
    COUNT(*) AS count
FROM raw_pos.truck_dev
GROUP BY make
ORDER BY make ASC;
```

最後のクエリの結果に何か奇妙なことに気づきましたか？データ品質の問題が確認できます。「Ford」と「Ford_」が別々のメーカーとして扱われています。シンプルな `UPDATE` ステートメントでこれを簡単に修正しましょう。

```sql
UPDATE raw_pos.truck_dev
    SET make = 'Ford'
    WHERE make = 'Ford_';
```
ここでは、make の値が `Ford_` の行を `Ford` に設定することを指定しています。これにより、Ford のメーカーにアンダースコアが付かなくなり、統一されたメーカー数が得られます。

#### ステップ 4 - SWAP を使った本番環境へのプロモート

開発テーブルがクリーンになり、正しくフォーマットされました。`SWAP WITH` コマンドを使って、即座に新しい本番テーブルとしてプロモートできます。これにより 2 つのテーブルがアトミックに入れ替えられます。

```sql
ALTER TABLE raw_pos.truck_details SWAP WITH raw_pos.truck_dev;
```

#### ステップ 5 - クリーンアップ

スワップが完了したので、新しい本番テーブルから不要な `truck_build` カラムをドロップできます。また、現在 `truck_dev` という名前になっている古い本番テーブルもドロップする必要があります。ただし、次のレッスンのために、メインテーブルを「誤って」ドロップします。

```sql
ALTER TABLE raw_pos.truck_details DROP COLUMN truck_build;

-- 誤って本番テーブルをドロップ！
DROP TABLE raw_pos.truck_details;
```

#### ステップ 6 - UNDROP によるデータリカバリ

大変です！誤って本番テーブル `truck_details` をドロップしてしまいました。幸い、Snowflake のタイムトラベル機能により即座に復元できます。`UNDROP` コマンドはドロップされたオブジェクトを復元します。

#### ステップ 7 - ドロップの確認

テーブルに対して `DESCRIBE` コマンドを実行すると、存在しないというエラーが表示されます。

```sql
DESCRIBE TABLE raw_pos.truck_details;
```

#### ステップ 8 - UNDROP でテーブルを復元

`truck_details` テーブルをドロップ前の状態に復元しましょう。

```sql
UNDROP TABLE raw_pos.truck_details;
```

> **[タイムトラベルと UNDROP](https://docs.snowflake.com/ja/user-guide/data-time-travel)**: Snowflake タイムトラベルは、定義された期間内の任意の時点での過去データへのアクセスを可能にします。これにより、変更または削除されたデータを復元できます。`UNDROP` はタイムトラベルの機能で、誤ってドロップした場合の復旧を簡単にします。

#### ステップ 9 - 復元の確認とクリーンアップ

テーブルが正常に復元されたことを SELECT で確認します。その後、実際の開発テーブル `truck_dev` を安全にドロップできます。

```sql
-- テーブルが復元されたことを確認
SELECT * from raw_pos.truck_details;

-- 実際の truck_dev テーブルをドロップ
DROP TABLE raw_pos.truck_dev;
```

### リソースモニター


#### 概要

コンピューティング使用量の監視は重要です。Snowflake はウェアハウスのクレジット使用量を追跡するリソースモニターを提供しています。クレジットクォータを定義し、しきい値に達したときにアクション（通知やサスペンドなど）をトリガーできます。

#### ステップ 1 - リソースモニターの作成

`my_wh` 用のリソースモニターを作成しましょう。このモニターは月間クォータ 100 クレジットで、クォータの 75% で通知を送信し、90% と 100% でウェアハウスをサスペンドします。まず、ロールが `accountadmin` であることを確認してください。

```sql
USE ROLE accountadmin;

CREATE OR REPLACE RESOURCE MONITOR my_resource_monitor
    WITH CREDIT_QUOTA = 100
    FREQUENCY = MONTHLY
    START_TIMESTAMP = IMMEDIATELY
    TRIGGERS ON 75 PERCENT DO NOTIFY
             ON 90 PERCENT DO SUSPEND
             ON 100 PERCENT DO SUSPEND_IMMEDIATE;
```

#### ステップ 2 - リソースモニターの適用

モニターが作成されたので、`my_wh` に適用します。

```sql
ALTER WAREHOUSE my_wh 
    SET RESOURCE_MONITOR = my_resource_monitor;
```

> 各設定の詳細については、[リソースモニターの操作に関するドキュメント](https://docs.snowflake.com/ja/user-guide/resource-monitors)を参照してください。

### バジェットの作成


#### 概要

リソースモニターがウェアハウスの使用量を追跡する一方、バジェットはすべての Snowflake コストを管理するより柔軟なアプローチを提供します。バジェットは任意の Snowflake オブジェクトの支出を追跡し、ドル金額のしきい値に達したときにユーザーに通知できます。

#### ステップ 1 - SQL でバジェットを作成

まず、SQL でバジェットオブジェクトを作成します。

```sql
CREATE OR REPLACE SNOWFLAKE.CORE.BUDGET my_budget()
    COMMENT = 'My Tasty Bytes Budget';
```

#### ステップ 2 - Snowsight のバジェットページ
Snowsight のバジェットページを確認しましょう。

**Admin** » **Cost Management** » **Budgets** に移動します。

![assets/vignette-1/budget_page.png](assets/vignette-1/budget_page.png)

**凡例:**
1. ウェアハウスコンテキスト
2. コスト管理ナビゲーション
3. 期間フィルター
4. 主要指標サマリー
5. 支出と予測トレンドチャート
6. バジェットの詳細

#### ステップ 3 - Snowsight でのバジェット設定

バジェットの設定は Snowsight の UI から行います。

1.  アカウントロールが `ACCOUNTADMIN` に設定されていることを確認します。左下隅で変更できます。
2.  作成した **MY_BUDGET** バジェットをクリックします。
3.  **Budget Details** をクリックしてバジェット詳細パネルを開き、右側のバジェット詳細パネルで **Edit** をクリックします。
4.  **Spending Limit** を `100` に設定します。
5.  確認済みの通知メールアドレスを入力します。
6.  **+ Tags & Resources** をクリックし、監視対象として **TB_101.ANALYTICS** スキーマと **TB_DE_WH** ウェアハウスを追加します。
7.  **Save Changes** をクリックします。
![assets/vignette-1/edit_budget.png](assets/vignette-1/edit_budget.png)

> バジェットの詳細なガイドについては、[Snowflake バジェットドキュメント](https://docs.snowflake.com/ja/user-guide/budgets)を参照してください。

### ユニバーサルサーチ


#### 概要

ユニバーサルサーチを使うと、アカウント内の任意のオブジェクトを簡単に見つけ、マーケットプレイスのデータ製品、関連する Snowflake ドキュメント、コミュニティナレッジベースの記事を探索できます。

#### ステップ 1 - オブジェクトの検索

試してみましょう。

1.  左側のナビゲーションメニューで **Search** をクリックします。
2.  検索バーに `truck` と入力します。
3.  結果を確認します。テーブルやビューなどのアカウント上のオブジェクトのカテゴリと、関連するドキュメントが表示されます。

![assets/vignette-1/universal_search_truck.png](assets/vignette-1/universal_search_truck.png)

#### ステップ 2 - 自然言語検索の使用

自然言語も使用できます。例えば、`Which truck franchise has the most loyal customer base?`（どのトラックフランチャイズが最も忠実な顧客基盤を持っていますか？）を検索してみてください。
ユニバーサルサーチは、質問への回答に役立つ可能性のあるカラムをハイライトしながら関連するテーブルやビューを返し、分析の優れた出発点を提供します。

![assets/vignette-1/universal_search_natural_language_query.png](assets/vignette-1/universal_search_natural_language_query.png)

## シンプルなデータパイプライン
![./assets/data_pipeline_header.png](./assets/data_pipeline_header.png)

### 概要

このビネットでは、Snowflake でシンプルな自動化データパイプラインを構築する方法を学びます。外部ステージから生の半構造化データを取り込むところから始まり、Snowflake のダイナミックテーブルの力を使ってそのデータを変換・強化し、新しいデータが到着すると自動的に最新状態を保つパイプラインを作成します。

### 学習内容
- 外部 S3 ステージからデータを取り込む方法。
- 半構造化 VARIANT データのクエリと変換方法。
- 配列を解析するための FLATTEN 関数の使用方法。
- ダイナミックテーブルの作成と連鎖方法。
- ELT パイプラインが新しいデータを自動的に処理する仕組み。
- 有向非巡回グラフ（DAG）を使ったパイプラインの可視化方法。

### 構築するもの
- データ取り込み用の外部ステージ。
- 生データ用のステージングテーブル。
- 3 つの連鎖したダイナミックテーブルを使ったマルチステップデータパイプライン。

### SQL を取得して SQL ファイルに貼り付けます。

**この[ファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/vignette-2-1.sql)の SQL を新しい SQL ファイルにコピーして貼り付け、Snowflake で手順に沿って進めてください。SQL ファイルの最後まで到達したら、「CoCo in Snowsight でパイプラインを作ってみる（任意）」または「Horizon によるガバナンス」の章に進んでください。**

### 外部ステージの取り込み


#### 概要

生のメニューデータは現在、CSV ファイルとして Amazon S3 バケットに保存されています。パイプラインを開始するには、まずこのデータを Snowflake に取り込む必要があります。S3 バケットを指すステージを作成し、`COPY` コマンドを使ってデータをステージングテーブルにロードします。

#### ステップ 1 - コンテキストの設定

まず、正しいデータベース、ロール、ウェアハウスを使用するようにセッションコンテキストを設定します。SQL ファイルの最初のいくつかのクエリを実行します。

```sql
ALTER SESSION SET query_tag = '{"origin":"sf_sit-is","name":"tb_zts","version":{"major":1, "minor":1},"attributes":{"is_quickstart":1, "source":"tastybytes", "vignette": "data_pipeline"}}';

USE DATABASE tb_101;
USE ROLE tb_data_engineer;
USE WAREHOUSE tb_de_wh;
```

#### ステップ 2 - ステージとステージングテーブルの作成

ステージは外部データファイルが保存されている場所を指定する Snowflake オブジェクトです。パブリック S3 バケットを指すステージを作成します。次に、この生データを保持するテーブルを作成します。

```sql
-- メニューステージを作成
CREATE OR REPLACE STAGE raw_pos.menu_stage
COMMENT = 'Stage for menu data'
URL = 's3://sfquickstarts/frostbyte_tastybytes/raw_pos/menu/'
FILE_FORMAT = public.csv_ff;

CREATE OR REPLACE TABLE raw_pos.menu_staging
(
    menu_id NUMBER(19,0),
    menu_type_id NUMBER(38,0),
    menu_type VARCHAR(16777216),
    truck_brand_name VARCHAR(16777216),
    menu_item_id NUMBER(38,0),
    menu_item_name VARCHAR(16777216),
    item_category VARCHAR(16777216),
    item_subcategory VARCHAR(16777216),
    cost_of_goods_usd NUMBER(38,4),
    sale_price_usd NUMBER(38,4),
    menu_item_health_metrics_obj VARIANT
);
```

#### ステップ 3 - ステージングテーブルへのデータコピー

ステージとテーブルが準備できたので、`COPY INTO` コマンドを使ってステージから `menu_staging` テーブルにデータをロードしましょう。

```sql
COPY INTO raw_pos.menu_staging
FROM @raw_pos.menu_stage;
```

> 
> **[COPY INTO TABLE](https://docs.snowflake.com/ja/sql-reference/sql/copy-into-table)**: この強力なコマンドはステージされたファイルから Snowflake テーブルにデータをロードします。これは一括データ取り込みの主要な方法です。

### 半構造化データ


#### 概要

Snowflake はネイティブの `VARIANT` データ型を使用して JSON などの半構造化データの処理に優れています。取り込んだカラムの 1 つ `menu_item_health_metrics_obj` には JSON が含まれています。クエリ方法を探ってみましょう。

#### ステップ 1 - VARIANT データのクエリ

生の JSON を見てみましょう。ネストされたオブジェクトと配列が含まれています。

```sql
SELECT menu_item_health_metrics_obj FROM raw_pos.menu_staging;
```

特別な構文を使って JSON 構造をナビゲートできます。コロン（`:`）は名前でキーにアクセスし、角括弧（`[]`）はインデックスで配列要素にアクセスします。`CAST` 関数またはダブルコロン（`::`）の省略記法を使って結果を明示的なデータ型にキャストすることもできます。

```sql
SELECT
    menu_item_name,
    CAST(menu_item_health_metrics_obj:menu_item_id AS INTEGER) AS menu_item_id, -- 'AS' を使ったキャスト
    menu_item_health_metrics_obj:menu_item_health_metrics[0]:ingredients::ARRAY AS ingredients -- ダブルコロン (::) 構文を使ったキャスト
FROM raw_pos.menu_staging;
```

#### ステップ 2 - FLATTEN を使った配列の解析

`FLATTEN` 関数は配列をアンネストするための強力なツールです。配列内の各要素に対して新しい行を生成します。すべてのメニュー項目のすべての食材のリストを作成するために使用してみましょう。

```sql
SELECT
    i.value::STRING AS ingredient_name,
    m.menu_item_health_metrics_obj:menu_item_id::INTEGER AS menu_item_id
FROM
    raw_pos.menu_staging m,
    LATERAL FLATTEN(INPUT => m.menu_item_health_metrics_obj:menu_item_health_metrics[0]:ingredients::ARRAY) i;
```

> 
> **[半構造化データ型](https://docs.snowflake.com/ja/sql-reference/data-types-semistructured)**: Snowflake の VARIANT、OBJECT、ARRAY 型を使用すると、厳密なスキーマを事前に定義することなく、半構造化データを直接保存してクエリできます。

### ダイナミックテーブル


#### 概要

フランチャイズは常に新しいメニュー項目を追加しています。この新しいデータを自動的に処理する方法が必要です。そのために、クエリの結果を宣言的に定義し、Snowflake がリフレッシュを処理することでデータ変換パイプラインを簡素化するよう設計された強力なツール「ダイナミックテーブル」を使用できます。

#### ステップ 1 - 最初のダイナミックテーブルの作成

ステージングテーブルからすべてのユニークな食材を抽出するダイナミックテーブルを作成することから始めます。`LAG` を「1 分」に設定します。これにより、このテーブルのデータがソースデータから遅れることができる最大時間が Snowflake に伝えられます。

```sql
CREATE OR REPLACE DYNAMIC TABLE harmonized.ingredient
    LAG = '1 minute'
    WAREHOUSE = 'TB_DE_WH'
AS
    SELECT
    ingredient_name,
    menu_ids
FROM (
    SELECT DISTINCT
        i.value::STRING AS ingredient_name, 
        ARRAY_AGG(m.menu_item_id) AS menu_ids
    FROM
        raw_pos.menu_staging m,
        LATERAL FLATTEN(INPUT => menu_item_health_metrics_obj:menu_item_health_metrics[0]:ingredients::ARRAY) i
    GROUP BY i.value::STRING
);
```

> 
> **[ダイナミックテーブル](https://docs.snowflake.com/ja/user-guide/dynamic-tables-about)**: ダイナミックテーブルは、基礎となるソースデータが変更されると自動的にリフレッシュされ、手動介入や複雑なスケジューリングなしに ELT パイプラインを簡素化してデータの新鮮さを確保します。

#### ステップ 2 - 自動リフレッシュのテスト

自動化を実際に確認しましょう。あるトラックが新しい食材（フランスバゲットとピクルス大根）を含むバインミーサンドイッチを追加しました。この新しいメニュー項目をステージングテーブルに挿入しましょう。

```sql
INSERT INTO raw_pos.menu_staging 
SELECT 
    10101, 15, 'Sandwiches', 'Better Off Bread', 157, 'Banh Mi', 'Main', 'Cold Option', 9.0, 12.0,
    PARSE_JSON('{"menu_item_health_metrics": [{"ingredients": ["French Baguette","Mayonnaise","Pickled Daikon","Cucumber","Pork Belly"],"is_dairy_free_flag": "N","is_gluten_free_flag": "N","is_healthy_flag": "Y","is_nut_free_flag": "Y"}],"menu_item_id": 157}');
```

`harmonized.ingredient` テーブルをクエリします。1 分以内に新しい食材が自動的に表示されるはずです。

```sql
-- 最大 1 分待ってからこのクエリを再実行する必要がある場合があります
SELECT * FROM harmonized.ingredient 
WHERE ingredient_name IN ('French Baguette', 'Pickled Daikon');
```

### パイプラインの構築


#### 概要

他のダイナミックテーブルから読み取るダイナミックテーブルをさらに作成することで、マルチステップパイプラインを構築できます。これにより、ソースから最終出力まで更新が自動的に流れるチェーン（有向非巡回グラフ＝DAG）が作成されます。

#### ステップ 1 - ルックアップテーブルの作成

食材をそれが使用されているメニュー項目にマッピングするルックアップテーブルを作成しましょう。このダイナミックテーブルは `harmonized.ingredient` ダイナミックテーブルから読み取ります。

```sql
CREATE OR REPLACE DYNAMIC TABLE harmonized.ingredient_to_menu_lookup
    LAG = '1 minute'
    WAREHOUSE = 'TB_DE_WH'   
AS
SELECT
    i.ingredient_name,
    m.menu_item_health_metrics_obj:menu_item_id::INTEGER AS menu_item_id
FROM
    raw_pos.menu_staging m,
    LATERAL FLATTEN(INPUT => m.menu_item_health_metrics_obj:menu_item_health_metrics[0]:ingredients) f
JOIN harmonized.ingredient i ON f.value::STRING = i.ingredient_name;
```

#### ステップ 2 - トランザクションデータの追加

注文テーブルにレコードを挿入して、バインミーサンドイッチ 2 つの注文をシミュレートしましょう。

```sql
INSERT INTO raw_pos.order_header
SELECT 
    459520441, 15, 1030, 101565, null, 200322900,
    TO_TIMESTAMP_NTZ('08:00:00', 'hh:mi:ss'),
    TO_TIMESTAMP_NTZ('14:00:00', 'hh:mi:ss'),
    null, TO_TIMESTAMP_NTZ('2022-01-27 08:21:08.000'),
    null, 'USD', 14.00, null, null, 14.00;
    
INSERT INTO raw_pos.order_detail
SELECT
    904745311, 459520441, 157, null, 0, 2, 14.00, 28.00, null;
```

#### ステップ 3 - 最終パイプラインテーブルの作成

最後に、最終のダイナミックテーブルを作成します。これは注文データと食材ルックアップテーブルを結合して、トラックごとの月次食材使用量のサマリーを作成します。このテーブルは他のダイナミックテーブルに依存しており、パイプラインを完成させます。

```sql
CREATE OR REPLACE DYNAMIC TABLE harmonized.ingredient_usage_by_truck 
    LAG = '2 minute'
    WAREHOUSE = 'TB_DE_WH'  
    AS 
    SELECT
        oh.truck_id,
        EXTRACT(YEAR FROM oh.order_ts) AS order_year,
        MONTH(oh.order_ts) AS order_month,
        i.ingredient_name,
        SUM(od.quantity) AS total_ingredients_used
    FROM
        raw_pos.order_detail od
        JOIN raw_pos.order_header oh ON od.order_id = oh.order_id
        JOIN harmonized.ingredient_to_menu_lookup iml ON od.menu_item_id = iml.menu_item_id
        JOIN harmonized.ingredient i ON iml.ingredient_name = i.ingredient_name
        JOIN raw_pos.location l ON l.location_id = oh.location_id
    WHERE l.country = 'United States'
    GROUP BY
        oh.truck_id,
        order_year,
        order_month,
        i.ingredient_name
    ORDER BY
        oh.truck_id,
        total_ingredients_used DESC;
```

#### ステップ 4 - 最終出力のクエリ

パイプラインの最終テーブルをクエリしましょう。リフレッシュが完了するまで数分待つと、前のステップで挿入した注文のバインミー 2 つの食材使用量が表示されます。パイプライン全体が自動的に更新されました。

```sql
-- 最大 2 分待ってからこのクエリを再実行する必要がある場合があります
SELECT
    truck_id,
    ingredient_name,
    SUM(total_ingredients_used) AS total_ingredients_used
FROM
    harmonized.ingredient_usage_by_truck
WHERE
    order_month = 1
    AND truck_id = 15
GROUP BY truck_id, ingredient_name
ORDER BY total_ingredients_used DESC;
```

### パイプラインの可視化


#### 概要

最後に、パイプラインの有向非巡回グラフ（DAG）を可視化しましょう。DAG はデータがテーブルを通じてどのように流れるかを示し、パイプラインの健全性とラグを監視するために使用できます。

#### ステップ 1 - グラフビューへのアクセス

Snowsight で DAG にアクセスするには：

1.  **Data** » **Database** に移動します。
2.  データベースオブジェクトエクスプローラーで、データベース **TB_101** とスキーマ **HARMONIZED** を展開します。
3.  **Dynamic Tables** をクリックします。
4.  作成したダイナミックテーブルのいずれか（例：`INGREDIENT_USAGE_BY_TRUCK`）を選択します。
5.  メインウィンドウの **Graph** タブをクリックします。

パイプラインの可視化が表示され、ベーステーブルからダイナミックテーブルへのデータフローが示されます。

![assets/vignette-2/dag.png](assets/vignette-2/dag.png)

## CoCo in Snowsight でパイプラインを作ってみる（任意）

### 概要

Snowflake には Snowsight に統合された AI エージェント **CoCo (Cortex Code)** があります。自然言語のプロンプトから SQL の作成・実行までを行えます。このセクションは任意ですが、先ほど Vignette 2 で体験したダイナミックテーブルのパイプラインを、今度は自分でゼロから CoCo に作らせてみましょう。

このハンズオン専用に、既存のデータや設定に影響を与えない隔離スキーマ `tb_101.coco_handson` を用意しています。CoCo にはこのスキーマの中だけで自由に作業してもらうので、他の Vignette の内容を壊す心配はありません。

> **安全に試せる理由：** CoCo は `CREATE`・`INSERT`・`DROP` などの書き込み系 SQL を実行する前に必ず確認ダイアログを表示します（「今回のみ許可」「このチャットでは常に許可」などを選択可能）。またこのリポジトリには `AGENTS.md` というガードレールファイルが含まれており、CoCo に対して「`tb_101.coco_handson` 以外のオブジェクトは変更・削除しない」ことを指示しています。Git 連携済みのワークスペースとしてこのリポジトリを開くと（**Projects** » **Workspaces** » **+ Add New** » **Git Repository** から `https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA` を指定）、`AGENTS.md` が自動的に読み込まれます。通常のワークシートで試す場合でも、上記の確認ダイアログにより誤操作は防止されます。

### 手順を取得します。

**この[ファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/vignette-2-2.md)の手順に沿って、Snowsight の CoCo (Cortex Code) パネルで進めてください。SQL ファイルは不要です。完了したら、「Horizon によるガバナンス」の章に進んでください。**

## Horizon によるガバナンス
![./assets/governance_header.png](./assets/governance_header.png)

### 概要

このビネットでは、Snowflake Horizon の強力なガバナンス機能のいくつかを探ります。ロールベースのアクセス制御（RBAC）の確認から始まり、自動データ分類、カラムレベルセキュリティのためのタグベースのマスキングポリシー、行アクセスポリシー、タグ伝播による下流オブジェクトへの自動ガバナンス継承、データ品質モニタリング、そして最後にトラストセンターによるアカウント全体のセキュリティ監視まで学びます。

### 学習内容
- Snowflake でのロールベースのアクセス制御（RBAC）の基礎。
- 機密データを自動的に分類してタグ付けする方法。
- ダイナミックデータマスキングによるカラムレベルセキュリティの実装方法。
- 行アクセスポリシーによる行レベルセキュリティの実装方法。
- タグ伝播（Tag Propagation）でビューや派生テーブルにガバナンスを自動継承させる方法。
- トラストセンターによるアカウントセキュリティの監視方法。

### 構築するもの
- カスタムの特権ロール（`tb_data_steward`）。
- PII の自動タグ付けのためのデータ分類プロファイル。
- `PROPAGATE` 設定済みの PII タグと、文字列・日付カラム用のタグベースマスキングポリシー。
- 国別にデータの可視性を制限する行アクセスポリシー。
- 上流テーブルからタグ・ポリシーが自動伝播する下流ビュー。

### SQL コードを取得して SQL ファイルに貼り付けます。

**この[ファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/vignette-3.sql)の SQL を新しい SQL ファイルにコピーして貼り付け、Snowflake で手順に沿って進めてください。**

**SQL ファイルの最後まで到達したら、[ステップ 29 - Snowflake Cortex AI](/en/developers/guides/zero-to-snowflake/)にスキップできます。**

### ロールとアクセス制御


#### 概要

Snowflake のセキュリティモデルは、ロールベースのアクセス制御（RBAC）と裁量的アクセス制御（DAC）のフレームワークに基づいています。アクセス権限はロールに割り当てられ、そのロールがユーザーに割り当てられます。これによりオブジェクトのセキュリティ保護のための強力で柔軟な階層が作成されます。

> 
> **[アクセス制御の概要](https://docs.snowflake.com/ja/user-guide/security-access-control-overview)**: セキュアなオブジェクト、ロール、権限、ユーザーを含む Snowflake のアクセス制御の主要概念の詳細については、こちらを参照してください。

#### ステップ 1 - コンテキストの設定と既存ロールの確認

まず、この演習のコンテキストを設定し、アカウントに既存するロールを確認しましょう。

```sql
USE ROLE useradmin;
USE DATABASE tb_101;
USE WAREHOUSE tb_dev_wh;

SHOW ROLES;
```

#### ステップ 2 - カスタムロールの作成

カスタムの `tb_data_steward` ロールを作成します。このロールは顧客データの管理と保護を担当します。

```sql
CREATE OR REPLACE ROLE tb_data_steward
    COMMENT = 'Custom Role';
```

システムロールとカスタムロールの典型的な階層は次のようになります：

```
                                +---------------+
                                | ACCOUNTADMIN  |
                                +---------------+
                                  ^    ^     ^
                                  |    |     |
                    +-------------+-+  |    ++-------------+
                    | SECURITYADMIN |  |    |   SYSADMIN   |<------------+
                    +---------------+  |    +--------------+             |
                            ^          |     ^        ^                  |
                            |          |     |        |                  |
                    +-------+-------+  |     |  +-----+-------+  +-------+-----+
                    |   USERADMIN   |  |     |  | CUSTOM ROLE |  | CUSTOM ROLE |
                    +---------------+  |     |  +-------------+  +-------------+
                            ^          |     |      ^              ^      ^
                            |          |     |      |              |      |
                            |          |     |      |              |    +-+-----------+
                            |          |     |      |              |    | CUSTOM ROLE |
                            |          |     |      |              |    +-------------+
                            |          |     |      |              |           ^
                            |          |     |      |              |           |
                            +----------+-----+---+--+--------------+-----------+
                                                 |
                                            +----+-----+
                                            |  PUBLIC  |
                                            +----------+
```
Snowflake システム定義ロールの定義：

- **ORGADMIN**: 組織レベルの操作を管理するロール。
- **ACCOUNTADMIN**: システムの最上位ロールで、アカウント内の限られた/管理されたユーザーにのみ付与する必要があります。
- **SECURITYADMIN**: グローバルに任意のオブジェクト付与を管理し、ユーザーとロールを作成・監視・管理できるロール。
- **USERADMIN**: ユーザーとロールの管理専用のロール。
- **SYSADMIN**: アカウントでウェアハウスとデータベースを作成する権限を持つロール。
- **PUBLIC**: すべてのユーザーとロールに自動的に付与される疑似ロール。セキュアなオブジェクトを所有でき、所有するものはアカウントの他のすべてのユーザーとロールが利用できます。

#### ステップ 3 - カスタムロールへの権限付与

権限を付与しないとロールでは何もできません。`securityadmin` ロールに切り替えて、新しい `tb_data_steward` ロールにウェアハウスの使用とデータベーススキーマおよびテーブルへのアクセスに必要な権限を付与しましょう。

```sql
USE ROLE securityadmin;

-- ウェアハウス使用権限を付与
GRANT OPERATE, USAGE ON WAREHOUSE tb_dev_wh TO ROLE tb_data_steward;

-- データベースとスキーマの使用権限を付与
GRANT USAGE ON DATABASE tb_101 TO ROLE tb_data_steward;
GRANT USAGE ON ALL SCHEMAS IN DATABASE tb_101 TO ROLE tb_data_steward;

-- テーブルレベルの権限を付与
GRANT SELECT ON ALL TABLES IN SCHEMA raw_customer TO ROLE tb_data_steward;
GRANT ALL ON SCHEMA governance TO ROLE tb_data_steward;
GRANT ALL ON ALL TABLES IN SCHEMA governance TO ROLE tb_data_steward;
```

#### ステップ 4 - 新しいロールの付与と使用

最後に、自分自身のユーザーに新しいロールを付与します。その後、`tb_data_steward` ロールに切り替えてクエリを実行し、アクセスできるデータを確認できます。

```sql
-- 自分のユーザーにロールを付与
SET my_user = CURRENT_USER();
GRANT ROLE tb_data_steward TO USER IDENTIFIER($my_user);

-- 新しいロールに切り替え
USE ROLE tb_data_steward;

-- テストクエリを実行
SELECT TOP 100 * FROM raw_customer.customer_loyalty;
```

クエリ結果を見ると、このテーブルに多くの個人識別情報（PII）が含まれていることがわかります。次のセクションでその保護方法を学びます。

### 分類と自動タグ付け


#### 概要

データガバナンスの重要な最初のステップは、機密データの特定と分類です。Snowflake Horizon の自動タグ付け機能は、スキーマ内のカラムを監視して機密情報を自動的に検出します。これらのタグを使用してセキュリティポリシーを適用できます。

> 
> **[自動分類](https://docs.snowflake.com/ja/user-guide/classify-auto)**: Snowflake がスケジュールに基づいて機密データを自動的に分類し、スケールでのガバナンスを簡素化する方法を学びます。

#### ステップ 1 - PII タグの作成と権限付与

`accountadmin` ロールを使って、`governance` スキーマに `pii` タグを作成します。タグ作成時に `PROPAGATE = ON_DEPENDENCY_AND_DATA_MOVEMENT` を指定することで、下流ビューや CTAS 派生テーブルにもタグが自動伝播するようになります（Enterprise Edition 以上）。また、`tb_data_steward` ロールに分類を実行するために必要な権限を付与します。

```sql
USE ROLE accountadmin;

-- PROPAGATE 設定でタグを作成（依存オブジェクトとデータ移動の双方に伝播）
CREATE OR REPLACE TAG governance.pii
    ALLOWED_VALUES 'TRUE', 'FALSE'
    PROPAGATE = ON_DEPENDENCY_AND_DATA_MOVEMENT;

GRANT APPLY TAG ON ACCOUNT TO ROLE tb_data_steward;
GRANT EXECUTE AUTO CLASSIFICATION ON SCHEMA raw_customer TO ROLE tb_data_steward;
GRANT DATABASE ROLE SNOWFLAKE.CLASSIFICATION_ADMIN TO ROLE tb_data_steward;
GRANT CREATE SNOWFLAKE.DATA_PRIVACY.CLASSIFICATION_PROFILE ON SCHEMA governance TO ROLE tb_data_steward;
```

> **タグ伝播のタイプ**: `ON_DEPENDENCY` はビュー/動的テーブル等の依存オブジェクトに継続的に伝播。`ON_DATA_MOVEMENT` は CTAS / INSERT / MERGE / COPY INTO 実行時にスナップショットで伝播。詳細は[自動タグ伝播のドキュメント](https://docs.snowflake.com/ja/user-guide/object-tagging/propagation)を参照。

#### ステップ 2 - 分類プロファイルの作成

`tb_data_steward` として分類プロファイルを作成します。このプロファイルは自動タグ付けの動作方法を定義します。

```sql
USE ROLE tb_data_steward;

CREATE OR REPLACE SNOWFLAKE.DATA_PRIVACY.CLASSIFICATION_PROFILE
  governance.tb_classification_profile(
    {
      'minimum_object_age_for_classification_days': 0,
      'maximum_classification_validity_days': 30,
      'auto_tag': true
    });
```

#### ステップ 3 - セマンティックカテゴリの PII タグへのマッピング

次に、`SEMANTIC_CATEGORY` が `NAME`、`PHONE_NUMBER`、`EMAIL` などの一般的な PII タイプと一致するカラムに `governance.pii` タグを適用するよう分類プロファイルに指示するマッピングを定義します。

```sql
CALL governance.tb_classification_profile!SET_TAG_MAP(
  {'column_tag_map':[
    {
      'tag_name':'tb_101.governance.pii',
      'tag_value':'TRUE',
      'semantic_categories':['NAME', 'PHONE_NUMBER', 'POSTAL_CODE', 'DATE_OF_BIRTH', 'CITY', 'EMAIL']
    }]});
```

#### ステップ 4 - 分類の実行と結果の確認

`customer_loyalty` テーブルで分類プロセスを手動でトリガーしましょう。その後、`INFORMATION_SCHEMA` をクエリして自動的に適用されたタグを確認できます。

```sql
-- 分類をトリガー
CALL SYSTEM$CLASSIFY('tb_101.raw_customer.customer_loyalty', 'tb_101.governance.tb_classification_profile');

-- 適用されたタグを確認（第2引数は VIEW でも 'TABLE' を指定）
SELECT 
    column_name,
    tag_database,
    tag_schema,
    tag_name,
    tag_value,
    apply_method
FROM TABLE(
    tb_101.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('tb_101.raw_customer.customer_loyalty', 'TABLE')
);
```

PII として識別されたカラムにカスタムの `governance.pii` タグが `apply_method = AUTO` で適用されていることに注目してください。

### マスキングポリシー


#### 概要

機密カラムにタグが付いたので、ダイナミックデータマスキングを使ってそれらを保護できます。マスキングポリシーはスキーマレベルのオブジェクトで、クエリ時にユーザーが元のデータを見るか、マスクされたバージョンを見るかを決定します。これらのポリシーを `pii` タグに直接適用できます。

> 
> **[カラムレベルセキュリティ](https://docs.snowflake.com/ja/user-guide/security-column-intro)**: カラムレベルセキュリティには、機密データを保護するためのダイナミックデータマスキングと外部トークン化が含まれます。

#### ステップ 1 - マスキングポリシーの作成

文字列データをマスクするポリシーと日付データをマスクするポリシーの 2 つを作成します。ロジックはシンプルです：ユーザーのロールが特権を持っていない場合（`ACCOUNTADMIN` または `TB_ADMIN` でない場合）、マスクされた値を返します。それ以外の場合は元の値を返します。

```sql
-- 機密文字列データのマスキングポリシーを作成
CREATE OR REPLACE MASKING POLICY governance.mask_string_pii AS (original_value STRING)
RETURNS STRING ->
  CASE WHEN
    CURRENT_ROLE() NOT IN ('ACCOUNTADMIN', 'TB_ADMIN')
    THEN '****MASKED****'
    ELSE original_value
  END;

-- 機密 DATE データのマスキングポリシーを作成
CREATE OR REPLACE MASKING POLICY governance.mask_date_pii AS (original_value DATE)
RETURNS DATE ->
  CASE WHEN
    CURRENT_ROLE() NOT IN ('ACCOUNTADMIN', 'TB_ADMIN')
    THEN DATE_TRUNC('year', original_value)
    ELSE original_value
  END;
```

#### ステップ 2 - タグへのマスキングポリシーの適用

タグベースのガバナンスの力は、タグにポリシーを一度適用することから来ています。このアクションにより、そのタグを持つすべてのカラム（現在と将来）が自動的に保護されます。

```sql
ALTER TAG governance.pii SET
    MASKING POLICY governance.mask_string_pii,
    MASKING POLICY governance.mask_date_pii;
```

#### ステップ 3 - ポリシーのテスト

作業をテストしましょう。まず、権限のない `public` ロールに切り替えてテーブルをクエリします。PII カラムがマスクされているはずです。

```sql
USE ROLE public;
SELECT TOP 100 * FROM raw_customer.customer_loyalty;
```

次に、特権ロール `tb_admin` に切り替えます。データが完全に表示されるはずです。

```sql
USE ROLE tb_admin;
SELECT TOP 100 * FROM raw_customer.customer_loyalty;
```

### 行アクセスポリシー


#### 概要

カラムのマスキングに加え、Snowflake では行アクセスポリシーを使ってユーザーに表示される行をフィルタリングできます。ポリシーは、ユーザーのロールまたは他のセッション属性に基づく定義したルールに対して各行を評価します。

> 
> **[行レベルセキュリティ](https://docs.snowflake.com/ja/user-guide/security-row-intro)**: 行アクセスポリシーはクエリ結果で表示される行を決定し、きめ細かいアクセス制御を可能にします。

#### ステップ 1 - ポリシーマッピングテーブルの作成

行アクセスポリシーの一般的なパターンは、どのロールがどのデータを見ることができるかを定義するマッピングテーブルを使用することです。ロールを表示が許可されている `country` の値にマッピングするテーブルを作成します。

```sql
USE ROLE tb_data_steward;

CREATE OR REPLACE TABLE governance.row_policy_map
    (role STRING, country_permission STRING);

-- tb_data_engineer ロールが 'United States' データのみ見られるようにマッピング
INSERT INTO governance.row_policy_map
    VALUES('tb_data_engineer', 'United States');
```

#### ステップ 2 - 行アクセスポリシーの作成

ポリシー自体を作成します。このポリシーは、ユーザーのロールが管理者ロールである場合、またはユーザーのロールがマッピングテーブルに存在し、現在の行の `country` 値と一致する場合に `TRUE`（行が見えることを許可）を返します。

```sql
CREATE OR REPLACE ROW ACCESS POLICY governance.customer_loyalty_policy
    AS (country STRING) RETURNS BOOLEAN ->
        CURRENT_ROLE() IN ('ACCOUNTADMIN', 'SYSADMIN') 
        OR EXISTS 
            (
            SELECT 1 FROM governance.row_policy_map rp
            WHERE
                UPPER(rp.role) = CURRENT_ROLE()
                AND rp.country_permission = country
            );
```

#### ステップ 3 - ポリシーの適用とテスト

`customer_loyalty` テーブルの `country` カラムにポリシーを適用します。その後、`tb_data_engineer` ロールに切り替えてテーブルをクエリします。

```sql
-- ポリシーを適用
ALTER TABLE raw_customer.customer_loyalty
    ADD ROW ACCESS POLICY governance.customer_loyalty_policy ON (country);

-- ポリシーをテストするためにロールを切り替え
USE ROLE tb_data_engineer;

-- テーブルをクエリ
SELECT TOP 100 * FROM raw_customer.customer_loyalty;
```

結果セットには `country` が 'United States' の行のみが含まれているはずです。

### タグ伝播（Tag Propagation）


#### 概要

タグに `PROPAGATE` を設定すると、上流テーブルに付与した PII タグが**下流ビューや派生テーブルに自動伝播**します。これによりタグに紐付くマスキングポリシーや、テーブルに適用した行アクセスポリシーも、新規・既存の派生オブジェクトすべてに自動継承されるため、再設定の手間がなくなります。

> **[自動タグ伝播](https://docs.snowflake.com/ja/user-guide/object-tagging/propagation)**: ビュー / 動的テーブル等への依存伝播は継続的に同期され、CTAS や INSERT 等のデータ移動はスナップショットで伝播します。

#### ステップ 1 - 下流ビューの作成

`customer_loyalty` の PII カラムを参照する下流ビューを `tb_data_engineer` ロールで作成します。

```sql
USE ROLE tb_data_engineer;
USE WAREHOUSE tb_dev_wh;

CREATE OR REPLACE VIEW tb_101.governance.customer_pii_downstream_v
    COMMENT = 'Tag Propagation 確認用: customer_loyalty の PII カラムを参照する下流ビュー'
AS
SELECT
    customer_id, first_name, last_name, e_mail, phone_number,
    birthday_date, city, postal_code, country
FROM tb_101.raw_customer.customer_loyalty;
```

#### ステップ 2 - 伝播の確認

下流ビューに上流テーブルのタグが自動伝播していることを `TAG_REFERENCES_ALL_COLUMNS` で確認します。

```sql
USE ROLE accountadmin;
SELECT column_name, tag_name, tag_value
FROM TABLE(
    tb_101.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('tb_101.governance.customer_pii_downstream_v', 'TABLE')
);
```

上流の `customer_loyalty` で PII と判定された 7 カラム（`first_name`, `last_name`, `e_mail`, `phone_number`, `birthday_date`, `city`, `postal_code`）すべてに `pii` タグが伝播しているはずです。

#### ステップ 3 - ポリシーの自動継承確認

`tb_data_engineer` ロールで下流ビューをクエリすると、マスキング（PII カラムが `****MASKED****`）と行アクセス（米国のみ）が **自動で適用**されます。下流ビューには何も設定していないにもかかわらず、上流テーブルのポリシーがそのまま効いていることを確認してください。

```sql
USE ROLE tb_data_engineer;
SELECT TOP 50 * FROM tb_101.governance.customer_pii_downstream_v;
```

> **ポイント**: ビューを再作成したり、新規派生資産にポリシーを再設定する必要はありません。タグ伝播 + タグベースのポリシー適用により、ガバナンスがリネージに沿って自動的に拡張されます。

### トラストセンター


#### 概要

トラストセンターは、Snowflake アカウント全体のセキュリティリスクを監視するための集中型ダッシュボードを提供します。スケジュールされたスキャナーを使って、MFA の欠如、過剰な権限を持つロール、非アクティブなユーザーなどの問題を確認し、推奨アクションを提供します。

> 
> **[トラストセンターの概要](https://docs.snowflake.com/ja/user-guide/trust-center/overview)**: トラストセンターは、アカウントのセキュリティリスクを評価・監視するための自動チェックを可能にします。

#### ステップ 1 - 権限の付与とトラストセンターへの移動

まず、`ACCOUNTADMIN` が `TRUST_CENTER_ADMIN` アプリケーションロールをユーザーまたはロールに付与する必要があります。`tb_admin` ロールに付与します。

```sql
USE ROLE accountadmin;
GRANT APPLICATION ROLE SNOWFLAKE.TRUST_CENTER_ADMIN TO ROLE tb_admin;
USE ROLE tb_admin; 
```

Snowsight UI でトラストセンターに移動します：

1.  左側ナビゲーションバーの **Monitoring** タブをクリックします。
2.  **Trust Center** をクリックします。

#### ステップ 2 - スキャナーパッケージの有効化

デフォルトでは、ほとんどのスキャナーパッケージが無効になっています。アカウントのセキュリティ態勢を包括的に確認するために有効化しましょう。

1.  トラストセンターで **Scanner Packages** タブをクリックします。
2.  **CIS Benchmarks** をクリックします。

![assets/vignette-4/trust_center_scanner_packages.png](assets/vignette-4/trust_center_scanner_packages.png)

3.  **Enable Package** ボタンをクリックします。

![assets/vignette-4/trust_center_cis_scanner_package.png](assets/vignette-4/trust_center_cis_scanner_package.png)

4.  モーダルで **Frequency** を `Monthly` に設定して **Continue** をクリックします。

![assets/vignette-4/enable_scanner_package.png](assets/vignette-4/enable_scanner_package.png)

5.  **Threat Intelligence** スキャナーパッケージでも同じ手順を繰り返します。

#### ステップ 3 - 結果の確認

スキャナーが実行されるまで少し待った後、**Findings** タブに戻ります。

  - 重大度別の違反のサマリーダッシュボードが表示されます。
  - 下のリストには各違反、その重大度、検出したスキャナーが詳細に示されます。
  - 任意の違反をクリックすると、サマリーと推奨される修復手順を含む詳細ペインが開きます。
  - リストを重大度、ステータス、またはスキャナーパッケージでフィルタリングして、最も重要な問題に集中できます。

![assets/vignette-4/trust_center_violation_detail_pane.png](assets/vignette-4/trust_center_violation_detail_pane.png)

この強力なツールにより、Snowflake アカウントのセキュリティ健全性について継続的で実行可能な概要が得られます。

## Snowflake Cortex AI


### 概要

Snowflake Cortex AI に焦点を当てた第4章ハンズオンへようこそ！

本章の一貫するテーマは **「生の非構造化データはそのままだと集計も安全な共有もできない。AI 関数でタグ付け・PII マスクして『AI-Ready』に整え、構造化データと突き合わせて初めてビジネス価値（誰の・どこの・いくらの問題か）が出る。さらにその AI-Ready 統合データを土台にすれば、高精度な検索・BI・Agent・本番パイプラインまで一気通貫で立ち上がる」** です。

東京エリアのフードトラックに寄せられた顧客レビュー（2022年7〜10月・300件）を題材に、前半（**4-1: Data Foundation 編**）で非構造化テキストを AI-Ready 化して構造化マスタと結合し、後半（**4-2: Consumption & Production 編**）で同じ統合データを検索・公式指標・Dashboard 2.0・Cortex Agent・カスタム AI 関数へと展開します。

- Snowflake Cortex AI の詳細については、[Snowflake AI および ML 概要ドキュメント](https://docs.snowflake.com/ja/guides-overview-ai-features)を参照してください。

### 学習内容

* `AI_TRANSLATE`・`AI_FILTER`・`AI_CLASSIFY`・`AI_SENTIMENT`・`AI_EXTRACT`・`AI_COMPLETE`（JSON Schema）・`AI_REDACT`・`AI_SIMILARITY`・`AI_AGG` を目的に応じて使い分ける方法。
* 非構造化データの AI 推論結果と構造化データ（注文・トラック・オーナー・顧客 LTV）を `JOIN` し、真因と財務インパクト（リスク LTV・離反顧客数）を特定する方法。
* CoCo in Snowsight を使って、分析結果から役員向けの **HTML レポート** と現場定点モニタリング用の **Dashboard 2.0（`.dash`）** を作り分ける方法。
* AI-Ready 統合テーブルを共通ソースとして **Cortex Search**・**Semantic View / Cortex Analyst**・**Cortex Agent（Snowflake Intelligence / CoWork）** を連携させる方法。
* **`CREATE AI FUNCTION`** で複合 AI ロジックを共通関数としてパッケージ化し、日々の本番運用に定着させる方法。

### 構築するもの

* AI タグ＋PII マスク済み本文＋構造化マスタ／顧客 LTV を統合した **`TB_101.ANALYTICS.TOKYO_VOICE_X_SALES`** テーブル。
* 役員向けスナップショット配布用の **「東京フードトラック運営 緊急改善ブリーフ」HTML レポート**（Must①）。
* PII 保護・AI タグ属性フィルタ対応の **`TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH`**（Cortex Search Service）。
* クレーム率・リスク LTV・離反顧客数を一元定義した **`TB_101.SEMANTIC_LAYER.TOKYO_VOICE_SALES_SV`**（Semantic View）。
* 現場モニタリング用の **Dashboard 2.0（`.dash`）**（Must②）および構造化×非構造化を自律横断する **`TB_101.SEMANTIC_LAYER.TOKYO_VOICE_BI_AGENT`**（Cortex Agent）。
* 新着レビューを1行の SQL で構造化タグ付けするカスタム AI 関数 **`TB_101.ANALYTICS.ANALYZE_TRUCK_REVIEW`**。

---

### Part 1 (4-1)：非構造化データの AI-Ready 化 × 構造化 JOIN → 役員向け HTML レポート

![./assets/ai_functions_header.png](./assets/ai_functions_header.png)

#### SQL コードを取得して実行する

**この[ファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/vignette-4_1.sql)（Git 連携済み Workspaces 内では `scripts/vignette-4_1.sql`）を開き、上から順番にクエリを実行して進めてください。**

#### 4-1 の進行ステップ（全9ステップ）

| ステップ | 使用する機能 | ビジネスの問いと到達点 |
| --- | --- | --- |
| **Step 0** | データ確認 | 東京エリア（2022年7〜10月）のレビュー300件（日本語270件・英語30件）を確認する |
| **Step 1** | `AI_TRANSLATE` | 英語レビューを言語自動判定（`'' -> 'ja'`）で日本語化する（固有名詞の意訳に備え、AI 抽出処理には原文列を残す） |
| **Step 2** | `AI_FILTER` | キーワード辞書なしで運営・待ち時間・接客の不満を抽出する → 3ブランドだけ夜シフトのクレーム率が **約80%** と突出していることが判明 |
| **Step 3** | `AI_CLASSIFY` / `AI_SENTIMENT` | 「料理の味」は高評価のまま「待ち時間・接客」だけが悪化していることを定量化する（分類ラベルに `'Positive'` を入れる重要性も確認） |
| **Step 4** | `AI_EXTRACT` | 質問形式で「言及メニュー名」「不満内容」「再来店意向」を手軽に抜き出す |
| **Step 5** | `AI_COMPLETE` (JSON Schema) | `response_format` で型と選択肢（enum）を厳密固定し、全300件に6項目の AI タグを一括付与して `tokyo_reviews_enriched` テーブルに保存する |
| **Step 6【山場】** | **構造化データとの `JOIN`** | `order_header`・`truck`・`franchise`・顧客 LTV と結合して **`tokyo_voice_x_sales`** を作成 → 別々に見えていた3ブランドがすべて **同一オーナー `#181 Edward Clark` の非EVトラック** であり、夜シフトのリスク LTV が **$136,704**（VIP 28名・離反 24名）に上ることを特定 |
| **Step 7** | `AI_REDACT` | 第3章の列単位マスキングでは隠せない「自由記述本文中の氏名・電話番号・メール」が `[NAME]` `[PHONE_NUMBER]` `[EMAIL]` に伏せられていることを確認 |
| **Step 8** | `AI_SIMILARITY` | 1行ベクトル類似度で類似クレームを検索し、「スケールの壁」と「評価の向き（夜でも迅速な EV 称賛の混入）の壁」から **4-2 Cortex Search** の必要性を確認 |
| **Step 9** | `AI_AGG` | `#181` 夜シフトのクレーム48件を1回で集約し、根本原因3つと来週からの現場改善アクションを生成 |

#### 【Must①】CoCo in Snowsight で役員向け「緊急改善ブリーフ」HTML レポートを作成する

Step 9 まで実行したら、Snowsight 右下の **CoCo (Cortex Code)** パネル（または Workspaces の **+ Add New » Report**）を開き、以下のプロンプトを送信して1枚の HTML レポートを生成します。

```text
tb_data_engineer ロールと tb_de_wh ウェアハウスを使ってください。
TB_101.ANALYTICS.TOKYO_VOICE_X_SALES を分析し、Tasty Bytes 日本事業部の役員向けに
「東京フードトラック運営 緊急改善ブリーフ」の HTML レポートを作成してください。

含める内容:
1. エグゼクティブ KPI カード（対象レビュー数、全体クレーム率、Edward Clark 夜シフトのクレーム率、リスクLTV合計、クレーム後離反顧客数）
2. 「非構造化だけでは見えなかった真因」の比較チャート:
   - ブランド×シフト帯別クレーム率 vs フランチャイズオーナー×シフト帯別リスクLTVの対比
   - 料理の評価（food_sentiment）と運営評価（ops_sentiment）のギャップ
3. クレーム後に離反した高LTV顧客（VIP）の優先フォローリスト上位5件（必ず PII マスク済みの redacted_review 列を使用）
4. AI_AGG で集約した Edward Clark 夜シフト向けの具体的な改善アクション3点

デザイン: 白背景ベースのクリーンなビジネスレポート調（アクセントカラー #29B5E8）。日本語で作成してください。
```

> **ポイント：** HTML レポートはクエリ結果を埋め込んだ**静的スナップショット**です。元テーブルへの SELECT 権限を持たない役員にも Artifact として安全に共有でき、`redacted_review` 列を使っているため顧客の個人連絡先も漏洩しません。

---

### Part 2 (4-2)：AI-Ready 統合データを検索・指標・BI・Agent・本番関数へ展開する

![./assets/si_header.png](./assets/si_header.png)

#### SQL コードを取得して実行する

**この[ファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/vignette-4_2.sql)（Git 連携済み Workspaces 内では `scripts/vignette-4_2.sql`）を開き、手順に沿って進めてください。**

4-1 で作成した **`TB_101.ANALYTICS.TOKYO_VOICE_X_SALES`**（`CHANGE_TRACKING = TRUE`）を単一の共通ソースとして、5つのコンポーネントを順番に立ち上げます。

#### Step 1 - Cortex Search：ハイブリッド検索 ＋ AI タグ属性フィルタ ＋ PII 保護

![./assets/cortex_search_header.png](./assets/cortex_search_header.png)

`redacted_review` 列を検索対象（`ON`）、4-1 で付与した AI タグ（`is_complaint`, `category`）と構造化列をフィルタ属性（`ATTRIBUTES`）に指定して `TB_101.ANALYTICS.TOKYO_REVIEW_SEARCH` を作成します。

* **ハイブリッド検索の効果：** 4-1 Step 8 と同じ検索文を投げると、ベクトル検索＋キーワード検索＋再ランキングにより、フィルタなしの時点でも EV 称賛レビューの混入が消え、上位5件すべてが該当クレームになります。
* **AI タグ × 構造化属性での切り分け：** 「夜の時間帯の提供スピードとスタッフの対応」という中立な検索文でも、`vehicle_type = 'EV'` と `vehicle_type = '非EV' AND is_complaint = true` を切り替えるだけで「夜の複数名体制への称賛」と「夜のワンオペ不満」を自在に引き出せます。
* **PII 保護：** 「返金してほしいので連絡ください」で検索しても、インデックス自体が `redacted_review` から作られているため `[NAME]` `[PHONE_NUMBER]` `[EMAIL]` のまま安全に返ります。

#### Step 2 - Semantic View ＋ Cortex Analyst：構造化データ側の AI-Ready 化

![./assets/cortex_analyst_header.png](./assets/cortex_analyst_header.png)

`TB_101.SEMANTIC_LAYER.TOKYO_VOICE_SALES_SV` を作成し、「クレーム率」「リスク LTV」「クレーム後離反顧客数」などのビジネス指標定義を1か所に固定します。

* **質問①（集計）：** 「オーナー別・シフト帯別のクレーム率とリスクLTVを教えて。リスクLTVが大きい順に」と聞くと、`SEMANTIC_VIEW(...)` を使った正確な SQL が自動生成され、4-1 と完全一致する数値（80.0% / $136,704）が返ります。
* **質問②（本文の深掘り）：** 「Edward Clark の夜シフトで怒っているお客さんは具体的に何と言っていますか？」と聞くと、Semantic View には本文列がないため明確に「答えられない」と返ります。これが Step 4（Analyst と Search を束ねる Cortex Agent）への橋渡しになります。

#### Step 3 - 【Must②】Dashboard 2.0（`.dash`）：現場の定点モニタリング BI

Workspaces 上で動作する **Dashboard 2.0（`.dash`）** を使い、現場マネージャーが毎週確認するライブ BI を構築します。

* **完成見本をすぐ開く場合：** Git 連携済み Workspaces 内の [`scripts/tokyo_voice_x_sales.dash`](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/tokyo_voice_x_sales.dash) をクリックすると、8タイル＋共通フィルタ2種（オーナー／シフト帯）のダッシュボードが開きます。
* **CoCo で対話生成＆クリック連動（Chart Actions）を追加する場合：** Workspaces の **+ Add New » Dashboard**（または CoCo で `/dashboard`）から `vignette-4_2.sql` Step 3 記載のプロンプトを送り、表示後に **「リスクLTVの横棒グラフをクリックしたら、他のタイルとクレーム明細が連動して絞り込まれるように（Chart Actions）設定してください」** と1ターン追加指示してみてください。

| 比較観点 | HTML レポート（4-1 Must①） | Dashboard 2.0（4-2 Must②） | Snowflake CoWork × Agent（4-2 Step 4） | Streamlit in Snowflake（4-3 / 5章） |
| --- | --- | --- | --- | --- |
| **実行モデル** | 静的スナップショット（結果埋込） | ライブ SQL 実行（Vega-Lite / 複数タブ） | 自律ツール連携（Analyst + Search） | Python Web アプリ（独自 UI・入力処理） |
| **権限評価** | 閲覧者に元テーブル権限は不要 | **Caller's Rights**（3章ガバナンスが毎回適用） | **Caller's Rights**（閲覧者のロール権限で実行） | アプリ設定に応じた権限で動作 |
| **最適シーン** | 役員会議向けの1枚ブリーフ配布 | 現場の週次・日次定点モニタリング | 定型外の複合原因調査・改善案策定 | ファイルアップロード等を伴う業務アプリ |

#### Step 4 - Cortex Agent × Snowflake Intelligence (CoWork)：構造化×非構造化の自律連携

`VOICE_SALES_ANALYST`（Semantic View）と `REVIEW_SEARCH`（Cortex Search）を束ねた **`TB_101.SEMANTIC_LAYER.TOKYO_VOICE_BI_AGENT`** を作成し、`ALTER SNOWFLAKE INTELLIGENCE` で Snowflake Intelligence / CoWork に登録します。

CoWork（または `SNOWFLAKE.CORTEX.DATA_AGENT_RUN`）から以下の1問を投げてみてください：

```text
Edward Clark の夜シフトと Laura Perez（EVトラック）の夜シフトを比べて、クレーム率・リスクLTV・離反顧客数の差を示し、Edward Clark 側で実際にお客さんが書いている不満を口コミ3件の引用付きで要約したうえで、来週から着手すべき改善案を3つ提案してください。
```

Agent が自律的に **① Cortex Analyst で 80.0% vs 11.1%・$136,704 vs $9,133・離反24人 vs 0人を集計** し、同時に **② Cortex Search に `franchise_owner = 'Edward Clark' AND is_complaint = true` のフィルタを自分で組んで `review_id` 付きで口コミを引用** し、3つの改善アクションまで一発で回答します。

#### Step 5 - 4章の締め：`CREATE AI FUNCTION` で本番運用パイプラインに定着させる

翌月以降も毎日届くレビューに対し、毎回長い `AI_COMPLETE` の JSON Schema を書く必要はありません。`CREATE OR REPLACE AI FUNCTION tb_101.analytics.analyze_truck_review(review VARCHAR)` を定義すれば、わずか1行の `SELECT analyze_truck_review(review)` で日本語・英語の新着レビューに 4-1 と全く同じ構造化タグが付与されます。

新着データが統合テーブルに追加されれば、`Cortex Search`（`TARGET_LAG` 自動更新）・`Semantic View`・`Dashboard 2.0`・`Cortex Agent` まで手作業なしで反映されます。さらに精度検証や低コストモデルへの自動最適化を行いたい場合は、**Cortex AI Function Studio**（`AI_FUNCTION_EVALUATION` / `AI_FUNCTION_OPTIMIZATION`）で関数の呼び出しインターフェースを変えずに改善を回せます。

---

### Part 3 (4-3・任意)：マルチモーダル＆Cortex AI Playground

時間に余裕がある場合は、リポジトリ同梱の [`streamlit_apps/ai_functions_playground.py`](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/streamlit_apps/ai_functions_playground.py) を使って、PDF ドキュメント解析（`AI_PARSE_DOCUMENT`）や画像分類（`AI_CLASSIFY`）を含む各 Cortex AI 関数を GUI 上で自由に試すことができます（テストファイル配置用ステージ `tb_101.public.ai_playground_files` は `setup.sql` で作成済みです）。

## アプリとコラボレーション

![./assets/appscollab_header.png](./assets/appscollab_header.png)

### 概要

このビネットでは、Snowflake マーケットプレイスを通じた Snowflake のシームレスなデータコラボレーションを探ります。ライブですぐにクエリできるサードパーティデータセットを取得し、従来の ETL パイプラインを必要とせずにすぐに内部データと結合して新しいインサイトを解放することがいかに簡単かを見ていきます。

### 学習内容
- Snowflake マーケットプレイスでデータを検索して取得する方法。
- ライブの共有データを即座にクエリする方法。
- マーケットプレイスのデータと自分のアカウントデータを結合して強化されたビューを作成する方法。
- より深い分析のためにサードパーティの POI（Point of Interest）データを活用する方法。
- 複雑なクエリを構造化するために CTE（Common Table Expression）を使用する方法。

### 構築するもの
- 内部売上データと外部の気象データおよび POI データを組み合わせた強化された分析ビュー。

### SQL コードを取得して SQL ファイルに貼り付けます。

**この[ファイル](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/scripts/vignette-5.ipynb)の SQL コードを新しい SQL ファイルにコピーして貼り付け、Snowflake で手順に沿って進めてください。**

### Snowflake マーケットプレイスからのデータ取得


#### 概要

アナリストの一人が天気がフードトラックの売上にどのように影響するかを確認したいと考えています。そのために、Snowflake マーケットプレイスを使って Weather Source からライブの気象データを取得し、自分たちの売上データと直接結合します。マーケットプレイスにより、データの複製や ETL なしに、サードパーティプロバイダーからライブですぐにクエリできるデータにアクセスできます。

> 
> **[Snowflake マーケットプレイスの概要](https://docs.snowflake.com/ja/user-guide/data-sharing-intro)**: マーケットプレイスは、さまざまなサードパーティデータ、アプリケーション、AI 製品を発見してアクセスするための集中型ハブを提供します。

#### ステップ 1 - 初期コンテキストの設定

まず、マーケットプレイスからデータを取得するために必要な `accountadmin` ロールを使用するようにコンテキストを設定します。

```sql
USE DATABASE tb_101;
USE ROLE accountadmin;
USE WAREHOUSE tb_de_wh;
```

#### ステップ 2 - Weather Source データの取得

Snowsight UI でこれらの手順に従って Weather Source データを取得します：

1.  `ACCOUNTADMIN` ロールを使用していることを確認します。
2.  左側ナビゲーションメニューから **Data Products** » **Marketplace** に移動します。
3.  検索バーに `Weather Source frostbyte` と入力します。
![assets/vignette-5/weather_source_search.png](assets/vignette-5/weather_source_search.png)

4.  **Weather Source LLC: frostbyte** リスティングをクリックします。
![assets/vignette-5/weather_source_listing.png](assets/vignette-5/weather_source_listing.png)

5.  **Get** ボタンをクリックします。
6.  Options を展開し、**Database name** を `ZTS_WEATHERSOURCE` に変更します。
7.  **PUBLIC** ロールへのアクセスを付与します。
8.  **Get** をクリックします。

このプロセスにより、Weather Source データが新しいデータベースとしてアカウントで即座に利用可能になり、クエリの準備ができます。

### アカウントデータと共有データの統合


#### 概要

Weather Source データがアカウントに入ったので、アナリストは既存の Tasty Bytes データとの結合をすぐに開始できます。ETL ジョブの完了を待つ必要はありません。

#### ステップ 1 - 共有データの探索

`tb_analyst` ロールに切り替えて新しい気象データの探索を始めましょう。まず、共有で利用可能なすべての US 都市のリストと、いくつかの平均気象指標を取得します。

```sql
USE ROLE tb_analyst;

SELECT 
    DISTINCT city_name,
    AVG(max_wind_speed_100m_mph) AS avg_wind_speed_mph,
    AVG(avg_temperature_air_2m_f) AS avg_temp_f,
    AVG(tot_precipitation_in) AS avg_precipitation_in,
    MAX(tot_snowfall_in) AS max_snowfall_in
FROM zts_weathersource.onpoint_id.history_day
WHERE country = 'US'
GROUP BY city_name;
```

#### ステップ 2 - 強化されたビューの作成

生の `country` データと Weather Source 共有の過去の日次気象データを結合するビューを作成しましょう。これにより、Tasty Bytes が営業している都市の気象指標の統合ビューが得られます。

```sql
CREATE OR REPLACE VIEW harmonized.daily_weather_v
COMMENT = 'Weather Source Daily History filtered to Tasty Bytes supported Cities'
    AS
SELECT
    hd.*,
    TO_VARCHAR(hd.date_valid_std, 'YYYY-MM') AS yyyy_mm,
    pc.city_name AS city,
    c.country AS country_desc
FROM zts_weathersource.onpoint_id.history_day hd
JOIN zts_weathersource.onpoint_id.postal_codes pc
    ON pc.postal_code = hd.postal_code
    AND pc.country = hd.country
JOIN raw_pos.country c
    ON c.iso_country = hd.country
    AND c.city = hd.city_name;
```

#### ステップ 3 - 強化されたデータの分析と可視化

新しいビューを使って、2022 年 2 月のドイツ・ハンブルクの平均日次気温をクエリします。以下のクエリを実行し、Snowsight で直接折れ線グラフとして可視化します。

```sql
SELECT
    dw.country_desc,
    dw.city_name,
    dw.date_valid_std,
    AVG(dw.avg_temperature_air_2m_f) AS average_temp_f
FROM harmonized.daily_weather_v dw
WHERE dw.country_desc = 'Germany'
    AND dw.city_name = 'Hamburg'
    AND YEAR(date_valid_std) = 2022
    AND MONTH(date_valid_std) = 2
GROUP BY dw.country_desc, dw.city_name, dw.date_valid_std
ORDER BY dw.date_valid_std DESC;
```

1.  上記のクエリを実行します。
2.  **Results** ペインで **Chart** をクリックします。
3.  **Chart Type** を `Line` に設定します。
4.  **X-Axis** を `DATE_VALID_STD` に設定します。
5.  **Y-Axis** を `AVERAGE_TEMP_F` に設定します。

![./assets/vignette-5/line_chart.png](./assets/vignette-5/line_chart.png)

#### ステップ 4 - 売上と気象ビューの作成

さらに一歩進んで、`orders_v` ビューと新しい `daily_weather_v` を組み合わせ、売上が気象条件とどのように相関するかを確認しましょう。

```sql
CREATE OR REPLACE VIEW analytics.daily_sales_by_weather_v
COMMENT = 'Daily Weather Metrics and Orders Data'
AS
WITH daily_orders_aggregated AS (
    SELECT DATE(o.order_ts) AS order_date, o.primary_city, o.country,
        o.menu_item_name, SUM(o.price) AS total_sales
    FROM harmonized.orders_v o
    GROUP BY ALL
)
SELECT
    dw.date_valid_std AS date, dw.city_name, dw.country_desc,
    ZEROIFNULL(doa.total_sales) AS daily_sales, doa.menu_item_name,
    ROUND(dw.avg_temperature_air_2m_f, 2) AS avg_temp_fahrenheit,
    ROUND(dw.tot_precipitation_in, 2) AS avg_precipitation_inches,
    ROUND(dw.tot_snowdepth_in, 2) AS avg_snowdepth_inches,
    dw.max_wind_speed_100m_mph AS max_wind_speed_mph
FROM harmonized.daily_weather_v dw
LEFT JOIN daily_orders_aggregated doa
    ON dw.date_valid_std = doa.order_date
    AND dw.city_name = doa.primary_city
    AND dw.country_desc = doa.country
ORDER BY date ASC;
```

#### ステップ 5 - ビジネスの問いに答える

アナリストは「シアトル市場で大雨が売上数字にどのような影響を与えるか？」などの複雑なビジネスの問いに答えられるようになりました。

```sql
SELECT * EXCLUDE (city_name, country_desc, avg_snowdepth_inches, max_wind_speed_mph)
FROM analytics.daily_sales_by_weather_v
WHERE 
    country_desc = 'United States'
    AND city_name = 'Seattle'
    AND avg_precipitation_inches >= 1.0
ORDER BY date ASC;
```

Snowsight で再び結果を可視化しましょう。今度は棒グラフにします。

1.  上記のクエリを実行します。
2.  **Results** ペインで **Chart** をクリックします。
3.  **Chart Type** を `Bar` に設定します。
4.  **X-Axis** を `MENU_ITEM_NAME` に設定します。
5.  **Y-Axis** を `DAILY_SALES` に設定します。

![./assets/vignette-5/bar_chart.png](./assets/vignette-5/bar_chart.png)

### POI データの探索


#### 概要

アナリストはフードトラックの具体的な場所についてより多くのインサイトを得たいと考えています。Snowflake マーケットプレイスの別プロバイダー Safegraph から POI（Point of Interest）データを取得して、分析をさらに強化できます。

#### ステップ 1 - Safegraph POI データの取得

マーケットプレイスから Safegraph データを取得するには、前と同じ手順に従います。

1.  `ACCOUNTADMIN` ロールを使用していることを確認します。
2.  **Data Products** » **Marketplace** に移動します。
3.  検索バーに `safegraph frostbyte` と入力します。
4.  **Safegraph: frostbyte** リスティングを選択して **Get** をクリックします。
5.  Options を展開し、**Database name** を `ZTS_SAFEGRAPH` に設定します。
6.  **PUBLIC** ロールへのアクセスを付与します。
7.  **Get** をクリックします。

#### ステップ 2 - POI ビューの作成

内部の `location` データと Safegraph POI データを結合するビューを作成しましょう。

```sql
CREATE OR REPLACE VIEW harmonized.tastybytes_poi_v
AS 
SELECT 
    l.location_id, sg.postal_code, sg.country, sg.city, sg.iso_country_code,
    sg.location_name, sg.top_category, sg.category_tags,
    sg.includes_parking_lot, sg.open_hours
FROM raw_pos.location l
JOIN zts_safegraph.public.frostbyte_tb_safegraph_s sg 
    ON l.location_id = sg.location_id
    AND l.iso_country_code = sg.iso_country_code;
```

#### ステップ 3 - POI データと気象データの組み合わせ

これで 3 つのデータセット（内部データ、気象データ、POI データ）をすべて組み合わせることができます。2022 年の US で最も風の強いトラックの場所トップ 3 を見つけましょう。

```sql
SELECT TOP 3
    p.location_id, p.city, p.postal_code,
    AVG(hd.max_wind_speed_100m_mph) AS average_wind_speed
FROM harmonized.tastybytes_poi_v AS p
JOIN zts_weathersource.onpoint_id.history_day AS hd
    ON p.postal_code = hd.postal_code
WHERE
    p.country = 'United States'
    AND YEAR(hd.date_valid_std) = 2022
GROUP BY p.location_id, p.city, p.postal_code
ORDER BY average_wind_speed DESC;
```

#### ステップ 4 - 気象への耐性によるブランド分析

最後に、ブランドの耐性を判断するためのより複雑な分析を行います。CTE を使って最も風の強い場所を先に見つけ、それらの場所での「穏やかな日」と「風の強い日」の各トラックブランドの売上を比較します。これは、耐性の低いブランドに「風の強い日」プロモーションを提供するなどの運用上の意思決定に役立てることができます。

```sql
WITH TopWindiestLocations AS (
    SELECT TOP 3
        p.location_id
    FROM harmonized.tastybytes_poi_v AS p
    JOIN zts_weathersource.onpoint_id.history_day AS hd ON p.postal_code = hd.postal_code
    WHERE p.country = 'United States' AND YEAR(hd.date_valid_std) = 2022
    GROUP BY p.location_id, p.city, p.postal_code
    ORDER BY AVG(hd.max_wind_speed_100m_mph) DESC
)
SELECT
    o.truck_brand_name,
    ROUND(AVG(CASE WHEN hd.max_wind_speed_100m_mph <= 20 THEN o.order_total END), 2) AS avg_sales_calm_days,
    ZEROIFNULL(ROUND(AVG(CASE WHEN hd.max_wind_speed_100m_mph > 20 THEN o.order_total END), 2)) AS avg_sales_windy_days
FROM analytics.orders_v AS o
JOIN zts_weathersource.onpoint_id.history_day AS hd
    ON o.primary_city = hd.city_name AND DATE(o.order_ts) = hd.date_valid_std
WHERE o.location_id IN (SELECT location_id FROM TopWindiestLocations)
GROUP BY o.truck_brand_name
ORDER BY o.truck_brand_name;
```

### Streamlit in Snowflake の紹介

![./assets/streamlit-logo.png](./assets/streamlit-logo.png)

Streamlit は、機械学習とデータサイエンスのウェブアプリケーションを簡単に作成・共有するために設計されたオープンソースの Python ライブラリです。データ駆動型アプリの迅速な開発と展開を可能にします。

Streamlit in Snowflake は、開発者が Snowflake 内で直接アプリケーションを安全に構築、展開、共有できるようにします。この統合により、データや Application コードを外部システムに移動させることなく、Snowflake に保存されたデータを処理・利用するアプリを構築できます。
***
#### ステップ 1 - Streamlit アプリの作成
**2022 年 2 月の日本での各メニュー項目の売上データを表示・グラフ化する最初の Streamlit アプリを作成しましょう。**

1. まず、**Projects** » **Streamlit** に移動し、右上の青い「+ Streamlit App」ボタンをクリックして新しいアプリを作成します。

2. 「Create Streamlit App」ポップアップにこれらの値を入力します：
    - App title: Menu Item Sales
    - App location:
        - Database: tb_101
        - Schema: Analytics
    - App warehouse: tb_dev_wh
3. 「Create」をクリックします。
アプリが最初に読み込まれると、右ペインにサンプルアプリが表示され、左側のエディタペインにアプリのコードが表示されます。

4. すべてのコードを選択して削除します。
5. **次に、この[コード](https://github.com/sfc-gh-kminami/ZeroToSnowflake_JA/blob/main/streamlit_apps/jp_sales_dashboard.py)を空のエディタウィンドウにコピー＆ペーストし、右上の「Run」をクリックします。**

![./assets/vignette-5/create_streamlit_app.gif](./assets/vignette-5/create_streamlit_app.gif)

## まとめとリソース

#### 概要

おめでとうございます！Tasty Bytes - Zero to Snowflake の旅を無事完了しました。

ウェアハウスの構築と設定、データのクローンと変換、タイムトラベルによるドロップされたテーブルの復元、半構造化データの自動化データパイプラインの構築をすべて達成しました。また、シンプルな AISQL 関数で分析を生成し、Snowflake Copilot でワークフローを加速することで AI を使ってインサイトを解き放ちました。さらに、ロールとポリシーを使った堅牢なガバナンスフレームワークを実装し、Snowflake マーケットプレイスからのライブデータセットで自分のデータをシームレスに強化しました。

このクイックスタートを再実行したい場合は、SQL ファイルの最下部にある完全な `RESET` スクリプトを実行してください。

#### 学習内容のまとめ
- **ウェアハウスとパフォーマンス：** 仮想ウェアハウスの作成、管理、スケーリング方法、および Snowflake の結果キャッシュの活用方法。
- **データ変換：** 安全な開発のためのゼロコピークローニング、データの変換、タイムトラベルと `UNDROP` を使ったエラーからの即座の復元方法。
- **データパイプライン：** 外部ステージからのデータ取り込み、半構造化 `VARIANT` データの処理、ダイナミックテーブルを使った自動化 ELT パイプラインの構築方法。
- **Snowflake Cortex AI：** 顧客分析プラットフォームの構築のために Snowflake Cortex AI を活用する方法。
- **データガバナンス：** ロールベースのアクセス制御、自動化 PII 分類、タグベースのデータマスキング、行アクセスポリシーを使ったセキュリティフレームワークの実装方法。
- **データコラボレーション：** Snowflake マーケットプレイスからライブのサードパーティデータセットを発見・取得し、自分のデータとシームレスに結合して新しいインサイトを生成する方法。

#### リソース
- [仮想ウェアハウスと設定](https://docs.snowflake.com/ja/user-guide/warehouses-overview)
- [リソースモニター](https://docs.snowflake.com/ja/user-guide/resource-monitors)
- [バジェット](https://docs.snowflake.com/ja/user-guide/budgets)
- [ユニバーサルサーチ](https://docs.snowflake.com/ja/user-guide/ui-snowsight-universal-search)
- [外部ステージからの取り込み](https://docs.snowflake.com/ja/sql-reference/sql/copy-into-table)
- [半構造化データ](https://docs.snowflake.com/ja/sql-reference/data-types-semistructured)
- [ダイナミックテーブル](https://docs.snowflake.com/ja/user-guide/dynamic-tables-about)
- [ロールとアクセス制御](https://docs.snowflake.com/ja/user-guide/security-access-control-overview)
- [タグベースの分類](https://docs.snowflake.com/ja/user-guide/classify-auto)
- [マスキングポリシーによるカラムレベルセキュリティ](https://docs.snowflake.com/ja/user-guide/security-column-intro)
- [行アクセスポリシーによる行レベルセキュリティ](https://docs.snowflake.com/ja/user-guide/security-row-intro)
- [データメトリック関数](https://docs.snowflake.com/ja/user-guide/data-quality-intro)
- [トラストセンター](https://docs.snowflake.com/ja/user-guide/trust-center/overview)
- [データ共有](https://docs.snowflake.com/ja/user-guide/data-sharing-intro)
- [Snowflake Cortex の AI SQL 関数](https://docs.snowflake.com/ja/user-guide/snowflake-cortex/aisql)
- [Snowflake Cortex Search の概要](https://docs.snowflake.com/ja/user-guide/snowflake-cortex/cortex-search/cortex-search-overview)
- [Snowflake Cortex Analyst](https://docs.snowflake.com/ja/user-guide/snowflake-cortex/cortex-analyst)
