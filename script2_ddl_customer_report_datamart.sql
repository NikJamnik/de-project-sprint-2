-- DDL витрины customer_report_datamart
CREATE TABLE IF NOT EXISTS dwh.customer_report_datamart (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,                -- идентификатор записи
    customer_id BIGINT NOT NULL,                                    -- идентификатор заказчика (dwh.d_customer)
    customer_name VARCHAR,                                          -- ФИО заказчика
    customer_address VARCHAR,                                       -- адрес заказчика
    customer_birthday DATE,                                         -- дата рождения заказчика
    customer_email VARCHAR NOT NULL,                                -- email заказчика
    customer_spent NUMERIC(15,2) NOT NULL NOT NULL,                 -- сумма, которую потратил заказчик за месяц
    platform_money BIGINT NOT NULL,                                 -- 10% от суммы заказчика за месяц (доход платформы)
    count_order BIGINT NOT NULL,                                    -- количество заказов за месяц
    avg_price_order NUMERIC(10,2) NOT NULL,                         -- средняя стоимость заказа за месяц
    median_time_order_completed NUMERIC(10,1),                      -- медианное время (в днях) от создания до завершения за месяц
    top_product_category VARCHAR NOT NULL,                          -- самая популярная категория товаров за месяц
    top_craftsman_id BIGINT,                                        -- id самого популярного мастера у заказчика за месяц
    count_order_created BIGINT NOT NULL,                            -- созданные за месяц
    count_order_in_progress BIGINT NOT NULL,                        -- в изготовке за месяц
    count_order_delivery BIGINT NOT NULL,                           -- в доставке за месяц
    count_order_done BIGINT NOT NULL,                               -- завершённые за месяц
    count_order_not_done BIGINT NOT NULL,                           -- незавершённые за месяц
    report_period VARCHAR NOT NULL,                                 -- отчётный период ГГГГ-ММ
    CONSTRAINT customer_report_datamart_pk PRIMARY KEY (id)
);

-- DDL таблицы дат инкрементальных загрузок
CREATE TABLE IF NOT EXISTS dwh.load_dates_customer_report_datamart (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    load_dttm TIMESTAMP NOT NULL,
    CONSTRAINT load_dates_customer_report_datamart_pk PRIMARY KEY (id)
);

