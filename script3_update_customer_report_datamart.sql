WITH
dwh_delta AS (
    SELECT
        dcu.customer_id,
        dcu.customer_name,
        dcu.customer_address,
        dcu.customer_birthday,
        dcu.customer_email,
        fo.order_id,
        dp.product_id,
        dp.product_price,
        dp.product_type,
        dcr.craftsman_id,
        (fo.order_completion_date - fo.order_created_date) AS diff_order_date,
        fo.order_status,
        TO_CHAR(fo.order_created_date, 'yyyy-mm') AS report_period,
        crd.customer_id AS exist_customer_id,
        fo.load_dttm  AS fact_load_dttm,
        dcu.load_dttm AS customer_load_dttm,
        dp.load_dttm  AS products_load_dttm,
        dcr.load_dttm AS craftsman_load_dttm
    FROM dwh.f_order fo
    INNER JOIN dwh.d_customer dcu ON fo.customer_id = dcu.customer_id
    INNER JOIN dwh.d_product dp ON fo.product_id = dp.product_id
    INNER JOIN dwh.d_craftsman dcr ON fo.craftsman_id = dcr.craftsman_id
    LEFT  JOIN dwh.customer_report_datamart crd ON dcu.customer_id = crd.customer_id
    WHERE
        (fo.load_dttm  > COALESCE((SELECT MAX(load_dttm) FROM dwh.load_dates_customer_report_datamart), '1900-01-01'::timestamp)) OR
        (dcu.load_dttm > COALESCE((SELECT MAX(load_dttm) FROM dwh.load_dates_customer_report_datamart), '1900-01-01'::timestamp)) OR
        (dp.load_dttm  > COALESCE((SELECT MAX(load_dttm) FROM dwh.load_dates_customer_report_datamart), '1900-01-01'::timestamp)) OR
        (dcr.load_dttm > COALESCE((SELECT MAX(load_dttm) FROM dwh.load_dates_customer_report_datamart), '1900-01-01'::timestamp))
),
dwh_update_delta AS (
    SELECT DISTINCT dd.exist_customer_id AS customer_id
    FROM dwh_delta dd
    WHERE dd.exist_customer_id IS NOT NULL
),
base_insert AS (
    SELECT
        customer_id,
        customer_name,
        customer_address,
        customer_birthday,
        customer_email,
        SUM(product_price)::NUMERIC(15,2) AS customer_spent,
        (SUM(product_price) * 0.1)::BIGINT AS platform_money,
        COUNT(order_id) AS count_order,
        AVG(product_price)::NUMERIC(10,2) AS avg_price_order,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY diff_order_date) AS median_time_order_completed,
        SUM(CASE WHEN order_status = 'created' THEN 1 ELSE 0 END) AS count_order_created,
        SUM(CASE WHEN order_status = 'in progress' THEN 1 ELSE 0 END) AS count_order_in_progress,
        SUM(CASE WHEN order_status = 'delivery' THEN 1 ELSE 0 END) AS count_order_delivery,
        SUM(CASE WHEN order_status = 'done' THEN 1 ELSE 0 END) AS count_order_done,
        SUM(CASE WHEN order_status <> 'done' THEN 1 ELSE 0 END) AS count_order_not_done,
        report_period
    FROM dwh_delta
    WHERE exist_customer_id IS NULL
    GROUP BY customer_id, customer_name, customer_address, customer_birthday, customer_email, report_period
),
top_category_insert AS (
    SELECT DISTINCT ON (customer_id, report_period)
           customer_id, report_period, product_type AS top_product_category
    FROM (
        SELECT customer_id, report_period, product_type, COUNT(product_id) AS cnt
        FROM dwh_delta
        WHERE exist_customer_id IS NULL
        GROUP BY customer_id, report_period, product_type
    ) s
    ORDER BY customer_id, report_period, cnt DESC
),
top_craftsman_insert AS (
    SELECT DISTINCT ON (customer_id, report_period)
           customer_id, report_period, craftsman_id AS top_craftsman_id
    FROM (
        SELECT customer_id, report_period, craftsman_id, COUNT(order_id) AS cnt
        FROM dwh_delta
        WHERE exist_customer_id IS NULL
        GROUP BY customer_id, report_period, craftsman_id
    ) s
    ORDER BY customer_id, report_period, cnt DESC
),
dwh_delta_insert_result AS (
    SELECT
        b.customer_id,
        b.customer_name,
        b.customer_address,
        b.customer_birthday,
        b.customer_email,
        b.customer_spent,
        b.platform_money,
        b.count_order,
        b.avg_price_order,
        b.median_time_order_completed,
        tc.top_product_category,
        tm.top_craftsman_id,
        b.count_order_created,
        b.count_order_in_progress,
        b.count_order_delivery,
        b.count_order_done,
        b.count_order_not_done,
        b.report_period
    FROM base_insert b
    INNER JOIN top_category_insert  tc ON tc.customer_id  = b.customer_id AND tc.report_period = b.report_period
    INNER JOIN top_craftsman_insert tm ON tm.customer_id = b.customer_id AND tm.report_period = b.report_period
),
t1_update AS (
    SELECT
        dcu.customer_id,
        dcu.customer_name,
        dcu.customer_address,
        dcu.customer_birthday,
        dcu.customer_email,
        fo.order_id,
        dp.product_id,
        dp.product_price,
        dp.product_type,
        dcr.craftsman_id,
        (fo.order_completion_date - fo.order_created_date) AS diff_order_date,
        fo.order_status,
        TO_CHAR(fo.order_created_date, 'yyyy-mm') AS report_period
    FROM dwh.f_order fo
    INNER JOIN dwh.d_customer  dcu ON fo.customer_id  = dcu.customer_id
    INNER JOIN dwh.d_product   dp  ON fo.product_id   = dp.product_id
    INNER JOIN dwh.d_craftsman dcr ON fo.craftsman_id = dcr.craftsman_id
    INNER JOIN dwh_update_delta ud ON dcu.customer_id = ud.customer_id
),
base_update AS (
    SELECT
        customer_id,
        customer_name,
        customer_address,
        customer_birthday,
        customer_email,
        SUM(product_price)::NUMERIC(15,2) AS customer_spent,
        (SUM(product_price) * 0.1)::BIGINT AS platform_money,
        COUNT(order_id) AS count_order,
        AVG(product_price)::NUMERIC(10,2) AS avg_price_order,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY diff_order_date) AS median_time_order_completed,
        SUM(CASE WHEN order_status = 'created' THEN 1 ELSE 0 END) AS count_order_created,
        SUM(CASE WHEN order_status = 'in progress' THEN 1 ELSE 0 END) AS count_order_in_progress,
        SUM(CASE WHEN order_status = 'delivery' THEN 1 ELSE 0 END) AS count_order_delivery,
        SUM(CASE WHEN order_status = 'done' THEN 1 ELSE 0 END) AS count_order_done,
        SUM(CASE WHEN order_status <> 'done' THEN 1 ELSE 0 END) AS count_order_not_done,
        report_period
    FROM t1_update
    GROUP BY customer_id, customer_name, customer_address, customer_birthday, customer_email, report_period
),
top_category_update AS (
    SELECT DISTINCT ON (customer_id, report_period)
           customer_id, report_period, product_type AS top_product_category
    FROM (
        SELECT customer_id, report_period, product_type, COUNT(product_id) AS cnt
        FROM t1_update
        GROUP BY customer_id, report_period, product_type
    ) s
    ORDER BY customer_id, report_period, cnt DESC
),
top_craftsman_update AS (
    SELECT DISTINCT ON (customer_id, report_period)
           customer_id, report_period, craftsman_id AS top_craftsman_id
    FROM (
        SELECT customer_id, report_period, craftsman_id, COUNT(order_id) AS cnt
        FROM t1_update
        GROUP BY customer_id, report_period, craftsman_id
    ) s
    ORDER BY customer_id, report_period, cnt DESC
),
dwh_delta_update_result AS (
    SELECT
        b.customer_id,
        b.customer_name,
        b.customer_address,
        b.customer_birthday,
        b.customer_email,
        b.customer_spent,
        b.platform_money,
        b.count_order,
        b.avg_price_order,
        b.median_time_order_completed,
        tc.top_product_category,
        tm.top_craftsman_id,
        b.count_order_created,
        b.count_order_in_progress,
        b.count_order_delivery,
        b.count_order_done,
        b.count_order_not_done,
        b.report_period
    FROM base_update b
    INNER JOIN top_category_update  tc ON tc.customer_id  = b.customer_id AND tc.report_period = b.report_period
    INNER JOIN top_craftsman_update tm ON tm.customer_id = b.customer_id AND tm.report_period = b.report_period
),
insert_delta AS (
    INSERT INTO dwh.customer_report_datamart (
        customer_id,
        customer_name,
        customer_address,
        customer_birthday,
        customer_email,
        customer_spent,
        platform_money,
        count_order,
        avg_price_order,
        median_time_order_completed,
        top_product_category,
        top_craftsman_id,
        count_order_created,
        count_order_in_progress,
        count_order_delivery,
        count_order_done,
        count_order_not_done,
        report_period
    )
    SELECT
        customer_id,
        customer_name,
        customer_address,
        customer_birthday,
        customer_email,
        customer_spent,
        platform_money,
        count_order,
        avg_price_order,
        median_time_order_completed,
        top_product_category,
        top_craftsman_id,
        count_order_created,
        count_order_in_progress,
        count_order_delivery,
        count_order_done,
        count_order_not_done,
        report_period
    FROM dwh_delta_insert_result
),
update_delta AS (
    UPDATE dwh.customer_report_datamart AS tgt
    SET
        customer_name = u.customer_name,
        customer_address = u.customer_address,
        customer_birthday = u.customer_birthday,
        customer_email = u.customer_email,
        customer_spent = u.customer_spent,
        platform_money = u.platform_money,
        count_order = u.count_order,
        avg_price_order = u.avg_price_order,
        median_time_order_completed = u.median_time_order_completed,
        top_product_category = u.top_product_category,
        top_craftsman_id = u.top_craftsman_id,
        count_order_created = u.count_order_created,
        count_order_in_progress = u.count_order_in_progress,
        count_order_delivery = u.count_order_delivery,
        count_order_done = u.count_order_done,
        count_order_not_done = u.count_order_not_done,
        report_period = u.report_period
    FROM dwh_delta_update_result u
    WHERE tgt.customer_id = u.customer_id
      AND tgt.report_period = u.report_period
),
insert_load_date AS (
    INSERT INTO dwh.load_dates_customer_report_datamart (load_dttm)
    SELECT GREATEST(
               COALESCE(MAX(fact_load_dttm), NOW()),
               COALESCE(MAX(customer_load_dttm), NOW()),
               COALESCE(MAX(products_load_dttm), NOW()),
               COALESCE(MAX(craftsman_load_dttm), NOW())
           )
    FROM dwh_delta
)
SELECT 'increment customer datamart';

